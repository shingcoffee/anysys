---
title: "App setup"
summary: "Prepare a new environment: install gems, prepare and seed the databases, then seed the billing countable items and standard plans."
---

## Summary

A fresh checkout or a new server becomes usable in three steps: install dependencies, prepare the databases, and run the seeds. `bin/setup` covers the first two for development. `bin/rails db:seed` loads the platform records every environment needs (reserved roles, platform email variables, the OAuth desktop client, the platform-owner marketing site, and page skeletons).

Billing is seeded separately. `db/seeds.rb` does **not** create billing rows, and nothing creates them on a page view. Until you run `Billing::StandardPlans.seed!` (or `Billing::Countable::CatalogSync.call`), `/81721200/admin/maintenance/platform/billing/countable_items` is empty and there are no plans. Quotas still apply in the meantime: with no default plan, every customer gets the Starter limits as bootstrap capacity. See [Billing](billing).

## Flow

```text
bin/setup                      (development)
   |
   +-- bundle install
   +-- bin/rails db:prepare    create / migrate every database
   +-- bin/rails log:clear tmp:clear
   +-- exec bin/dev            skip with --skip-server
   |
bin/rails db:seed              every environment, idempotent
   |
   +-- reserved roles for every customer
   +-- platform email template variables
   +-- OAuth desktop client
   +-- platform-owner marketing site (only when missing)
   +-- page skeletons
   |
bin/rails runner 'Billing::StandardPlans.seed!'     once per environment
   |
   +-- Countable::CatalogSync.call   one CountableItem row per registry key
   +-- enable every registry item
   +-- create missing standard plans  free (default), starter, pro, enterprise
```

## Implementation

Development:

```bash
bin/setup --skip-server
bin/rails db:seed
bin/rails runner 'Billing::StandardPlans.seed!'
```

Production containers run `bin/rails db:prepare` from the entrypoint (see [Docker image](docker-image)). Run the seeds once against the production databases, for example with `docker exec` or `kamal app exec`:

```bash
bin/rails db:seed
bin/rails runner 'Billing::StandardPlans.seed!'
```

### Countable item seeding

`Billing::Countable::Registry` is the source of truth for what can be counted and limited. Each item has a key, a category and a period. `total` items count what exists now; `monthly` items count what was created in the current calendar month and reset on the 1st.

| Key | Item | Period | Category | Counts |
| --- | --- | --- | --- | --- |
| `page` | Pages | total | content | Pages owned by the customer |
| `entity` | Entities | total | content | Entities owned by the customer |
| `member` | Members | total | platform | Live users with the `member` role |
| `domain` | Domains | total | content | Entity domains |
| `email` | Emails | monthly | communications | Emails recorded this month, excluding suppressed ones |
| `sms` | SMS | monthly | communications | SMS recorded this month, excluding suppressed ones |
| `payment` | Payments | monthly | commerce | Payments that succeeded this month (by `paid_at`) |
| `user` | Users | total | platform | Live (not trashed) users of any role |
| `ai_conversation` | AI Assistant conversations | monthly | platform | Conversations started this month, archived ones included |
| `website_page` | Website pages | total | content | Website pages |

There are two entry points:

- `Billing::StandardPlans.seed!` — the full billing bootstrap, in one transaction. It runs `CatalogSync`, sets `enabled: true` on every registry item, and creates each standard plan whose `code` does not exist yet. The first plan (`free`) becomes the default only when no default plan exists.
- `Billing::Countable::CatalogSync.call` — the countable item rows only. It creates a missing row per registry key and fills `label`, `description`, `unit` and `category` from the locale only when blank. `period` comes from the registry for new rows. Positions follow registry order for new rows.

Both are idempotent and safe to re-run after a deploy that adds a registry key: the new key gets a row, existing rows keep their edits.

Standard plan limits (`Billing::StandardPlans::CATALOG`, `-1` means unlimited):

| Key | free | starter-monthly | pro-monthly | enterprise-monthly |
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

After seeding, the platform owner edits labels, visibility and plan limits at `/81721200/admin/maintenance/platform/billing/countable_items` and the plan editor. The period of a built-in item cannot be changed there.

### Enforcement

Every registry item is enforced through `Billing::Quota::Guard`, whether or not its catalog row is enabled or shown. The `enabled` flag only controls display. Each check runs where the record is created, inside the customer lock where one exists:

| Key | Checked in |
| --- | --- |
| `domain` | `EntityDomains::Activities::Save`, the `create_domain` operation, sub-system build preflight |
| `email` | `Emails::Quota.reserve` (after the daily cap) |
| `sms` | `Sms::Activities::Send` (after the daily cap) |
| `payment` | `Payments::Activities::Charge`, `ChargeToken`, the subscription charge cron, before a new attempt row |
| `user` | `Admin::Modules::Authentication::UsersController#create`, `Authentication::RegisterMember` (together with `member`) |
| `ai_conversation` | `AiAssistant::Activities::StartConversation`, `AiAssistant::Conversation.start_for` |
| `website_page` | `Websites::Activities::SavePage`, `Websites::Skeletons.apply!` |

Customer `81721200` is unlimited for every key.

## Where to pay attention

:::attention
`db:seed` does not seed billing. Run `Billing::StandardPlans.seed!` once per environment. Until then the countable items page is empty, no plan exists, and every customer falls back to the Starter limits.
:::

:::attention
`seed!` sets `enabled: true` on every registry item each time it runs, so it re-shows an item the owner hid. Use `Billing::Countable::CatalogSync.call` instead when you only need rows for newly added keys.
:::

:::attention
`seed!` never updates a plan whose `code` already exists. When a deploy adds a registry key, existing plans do not get a limit for it: a plan without the key treats it as unlimited, but a subscription's `plan_snapshot` without the key treats it as **0**. Set the new limit on each plan in the plan editor, and check live subscriptions whose snapshot predates the key, or those customers will be blocked for that item.
:::

:::note
Payment and AI conversation checks are not serialized under the customer lock (payments count settled payments; conversations lock the user). A burst of concurrent requests can exceed the limit by a small amount. Email and SMS campaigns that hit the monthly limit are deferred like the daily cap.
:::

## Key code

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
# Enforcing a limit at a creation point
guard = Billing::Quota::Guard.check(customer: customer, item_key: "website_page")
return failure(page, :base, guard.message) unless guard.allowed?

# Or raise a module-specific error
Billing::Quota::Guard.check!(customer: customer, item_key: "payment", error: Payments::Errors::PlanLimitReached)
```

```bash
# Inspect the seeded rows
bin/rails runner 'puts Billing::CountableItem.ordered.pluck(:key, :period, :enabled).map(&:inspect)'
```
