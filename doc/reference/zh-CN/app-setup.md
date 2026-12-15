---
title: "应用初始化"
summary: "初始化新环境：安装 gem，准备并填充数据库，再填充账单计量项与标准套餐。"
---

## 概要

新检出的代码或新服务器只需三步即可使用：安装依赖、准备数据库、运行种子数据。开发环境下 `bin/setup` 完成前两步。`bin/rails db:seed` 写入各环境都需要的平台记录（保留角色、平台邮件变量、OAuth 桌面客户端、平台所有者营销站点、页面骨架）。

账单数据需单独填充。`db/seeds.rb` **不会**创建账单记录，打开页面也不会创建。在运行 `Billing::StandardPlans.seed!`（或 `Billing::Countable::CatalogSync.call`）之前，`/81721200/admin/maintenance/platform/billing/countable_items` 为空，也没有任何套餐。此期间配额照常生效：没有默认套餐时，所有客户按 Starter 上限获得引导额度。详见[账单](billing)。

## 流程

```text
bin/setup                      （开发环境）
   |
   +-- bundle install
   +-- bin/rails db:prepare    创建／迁移全部数据库
   +-- bin/rails log:clear tmp:clear
   +-- exec bin/dev            加 --skip-server 跳过
   |
bin/rails db:seed              所有环境，幂等
   |
   +-- 为每个客户补齐保留角色
   +-- 平台邮件模板变量
   +-- OAuth 桌面客户端
   +-- 平台所有者营销站点（仅在缺失时）
   +-- 页面骨架
   |
bin/rails runner 'Billing::StandardPlans.seed!'     每个环境执行一次
   |
   +-- Countable::CatalogSync.call   每个注册键一条 CountableItem
   +-- 启用全部注册计量项
   +-- 创建缺失的标准套餐            free（默认）、starter、pro、enterprise
```

## 实现

开发环境：

```bash
bin/setup --skip-server
bin/rails db:seed
bin/rails runner 'Billing::StandardPlans.seed!'
```

生产容器由入口脚本执行 `bin/rails db:prepare`（见 [Docker 镜像](docker-image)）。种子数据需对生产数据库手动执行一次，例如通过 `docker exec` 或 `kamal app exec`：

```bash
bin/rails db:seed
bin/rails runner 'Billing::StandardPlans.seed!'
```

### 计量项填充

`Billing::Countable::Registry` 是可计量、可限额项目的唯一来源。每项有键、分类和周期。`total` 统计当前存量；`monthly` 统计当前自然月内新建的数量，每月 1 日重置。

| 键 | 计量项 | 周期 | 分类 | 统计口径 |
| --- | --- | --- | --- | --- |
| `page` | 页面 | total | content | 客户自有页面 |
| `entity` | 实体 | total | content | 客户自有实体 |
| `member` | 会员 | total | platform | 拥有 `member` 角色的有效用户 |
| `domain` | 业务域 | total | content | 实体业务域 |
| `email` | 邮件 | monthly | communications | 本月记录的邮件，不含已抑制 |
| `sms` | 短信 | monthly | communications | 本月记录的短信，不含已抑制 |
| `payment` | 收款 | monthly | commerce | 本月成功的收款（按 `paid_at`） |
| `user` | 用户 | total | platform | 任意角色的有效（未删除）用户 |
| `ai_conversation` | AI 助手会话 | monthly | platform | 本月新建的会话，含已归档 |
| `website_page` | 网站页面 | total | content | 网站页面 |

两个入口：

- `Billing::StandardPlans.seed!`：完整的账单初始化，在同一事务内执行。先运行 `CatalogSync`，再将所有注册计量项设为 `enabled: true`，并创建 `code` 尚不存在的标准套餐。仅当不存在默认套餐时，第一个套餐（`free`）才设为默认。
- `Billing::Countable::CatalogSync.call`：只处理计量项记录。为缺失的注册键建行；`label`、`description`、`unit`、`category` 仅在为空时按语言包填充。新行的 `period` 取自注册表，位置按注册顺序。

两者均幂等。部署新增注册键后可放心重跑：新键补建一行，已有行保留编辑。

标准套餐上限（`Billing::StandardPlans::CATALOG`，`-1` 表示不限）：

| 键 | free | starter-monthly | pro-monthly | enterprise-monthly |
| --- | --- | --- | --- | --- |
| `page` | 10 | 50 | 500 | -1 |
| `entity` | 5 | 25 | 200 | -1 |
| `member` | 1 | 5 | 25 | -1 |
| `domain` | 2 | 10 | 50 | -1 |
| `email` | 500 | 5,000 | 50,000 | -1 |
| `sms` | 50 | 500 | 5,000 | -1 |
| `payment` | 50 | 500 | 5,000 | -1 |
| `user` | 3 | 10 | 50 | -1 |
| `ai_conversation` | 20 | 100 | 1,000 | -1 |
| `website_page` | 10 | 25 | 200 | -1 |

填充后，平台所有者可在 `/81721200/admin/maintenance/platform/billing/countable_items` 与套餐编辑器中调整名称、显示与套餐上限。内置计量项的周期不可修改。

### 执行限额

所有注册计量项均经 `Billing::Quota::Guard` 执行限额，与其目录行是否启用或显示无关；`enabled` 只控制显示。检查发生在创建记录处，有客户锁的地方在锁内执行：

| 键 | 检查位置 |
| --- | --- |
| `domain` | `EntityDomains::Activities::Save`、`create_domain` 操作、子系统构建预检 |
| `email` | `Emails::Quota.reserve`（日上限之后） |
| `sms` | `Sms::Activities::Send`（日上限之后） |
| `payment` | `Payments::Activities::Charge`、`ChargeToken`、订阅扣款定时任务，均在新建尝试记录之前 |
| `user` | `Admin::Modules::Authentication::UsersController#create`、`Authentication::RegisterMember`（与 `member` 一并检查） |
| `ai_conversation` | `AiAssistant::Activities::StartConversation`、`AiAssistant::Conversation.start_for` |
| `website_page` | `Websites::Activities::SavePage`、`Websites::Skeletons.apply!` |

客户 `81721200` 的所有计量项均不限。

## 需要特别注意

:::attention
`db:seed` 不填充账单。每个环境需执行一次 `Billing::StandardPlans.seed!`。在此之前计量项页面为空、没有套餐，所有客户回落到 Starter 上限。
:::

:::attention
`seed!` 每次运行都会把所有注册计量项设为 `enabled: true`，会重新显示所有者已隐藏的项。若只需为新增键补建记录，改用 `Billing::Countable::CatalogSync.call`。
:::

:::attention
`seed!` 不会更新 `code` 已存在的套餐。部署新增注册键后，已有套餐不会获得该键的上限：套餐缺少该键视为不限，但订阅的 `plan_snapshot` 缺少该键视为 **0**。请在套餐编辑器中为每个套餐设置新上限，并核查快照早于该键的有效订阅，否则这些客户在该计量项上会被拦截。
:::

:::note
收款与 AI 会话的检查不在客户锁内串行（收款统计已结算记录；会话锁的是用户）。并发突发时可能少量超出上限。邮件与短信群发触达月上限时，与日上限一样顺延处理。
:::

## 关键代码

```ruby
# app/services/billing/standard_plans.rb
def self.seed!
  ApplicationRecord.transaction do
    Countable::CatalogSync.call
    CountableItem.where(key: Countable::Registry.keys).update_all(enabled: true)
    CATALOG.each_with_index do |attributes, position|
      next if Plan.exists?(code: attributes[:code])
      # ... Catalog::SavePlan.call(plan: Plan.new, params: params, limits: attributes[:limits])
    end
  end
end
```

```ruby
# app/services/billing/countable/registry.rb
total("domain", "content") { |customer| EntityDomain.for_customer(customer.id).count },
monthly("email", "communications") { |customer, month|
  Emails::Message.for_customer(customer.id).where(created_at: month).where.not(status: "suppressed").count
},
```

```ruby
# 在创建处执行限额
guard = Billing::Quota::Guard.check(customer: customer, item_key: "website_page")
return failure(page, :base, guard.message) unless guard.allowed?

# 或抛出模块专属错误
Billing::Quota::Guard.check!(customer: customer, item_key: "payment", error: Payments::Errors::PlanLimitReached)
```

```bash
# 查看已填充的记录
bin/rails runner 'puts Billing::CountableItem.ordered.pluck(:key, :period, :enabled).map(&:inspect)'
```
