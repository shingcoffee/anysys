# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Sources::BillingPurchasePrompt do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer, name: "Acme") }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:member) { create(:user, :member, customer: customer) }
  let(:other_admin) { create(:user, :admin) }
  let(:now) { Time.zone.parse("2026-12-15 12:00:00") }
  let(:path) { "/#{customer.id}/admin/dashboard" }

  def context_for(user: admin, current_path: path, customer: self.customer, **opts)
    Banners::Context.new(user: user, customer: customer, request_path: current_path, now: now, **opts)
  end

  def prompt_for(**attrs)
    Billing::PurchasePrompt::Prompt.new(**{
      kind: :free_plan,
      reason: nil,
      plan_name: "Starter",
      invoice_count: 0,
      invoice_id: nil,
      invoice_number: nil,
      outstanding: [],
      due_at: nil,
      overdue: false,
      access_deadline: nil
    }.merge(attrs))
  end

  def stub_prompt(prompt)
    allow(Billing::PurchasePrompt).to receive(:for).with(customer: customer, at: now).and_return(prompt)
  end

  it "is registered with the other banner sources" do
    expect(Banners::Sources.all).to include(
      described_class,
      Banners::Sources::PlatformContext,
      Banners::Sources::PlatformAnnouncements
    )
  end

  describe "viewer gating" do
    it "returns nothing for a nil user without querying the prompt" do
      expect(Billing::PurchasePrompt).not_to receive(:for)
      expect(described_class.messages(context_for(user: nil))).to eq([])
    end

    it "returns nothing for a member without querying the prompt" do
      expect(Billing::PurchasePrompt).not_to receive(:for)
      expect(described_class.messages(context_for(user: member))).to eq([])
    end

    it "returns nothing for a platform owner without querying the prompt" do
      owner = find_or_create_platform_owner
      expect(Billing::PurchasePrompt).not_to receive(:for)
      expect(described_class.messages(context_for(user: owner))).to eq([])
      expect(
        described_class.messages(context_for(user: owner, customer: customer, platform_owner_context: true))
      ).to eq([])
    end

    it "returns nothing for an admin of another customer without querying the prompt" do
      expect(Billing::PurchasePrompt).not_to receive(:for)
      expect(described_class.messages(context_for(user: other_admin))).to eq([])
    end

    it "returns nothing on billing settings paths without querying the prompt" do
      expect(Billing::PurchasePrompt).not_to receive(:for)
      expect(described_class.messages(context_for(current_path: admin_settings_billing_path(customer.id)))).to eq([])
      expect(described_class.messages(context_for(current_path: admin_settings_billing_invoices_path(customer.id)))).to eq([])
      expect(described_class.messages(context_for(current_path: "#{admin_settings_billing_path(customer.id)}/subscription"))).to eq([])
    end

    it "does not suppress the prompt when request_path is nil" do
      stub_prompt(prompt_for)
      expect(described_class.messages(context_for(current_path: nil))).not_to be_empty
    end

    it "returns nothing when the prompt is nil" do
      stub_prompt(nil)
      expect(described_class.messages(context_for)).to eq([])
    end
  end

  describe "free plan" do
    it "emits a dismissible promotion with the plan name and Compare plans action" do
      stub_prompt(prompt_for)
      message = described_class.messages(context_for).first

      expect(message.key).to eq("billing_purchase_prompt-free_plan")
      expect(message.severity).to eq(:promotion)
      expect(message.title).to eq("Your account is on the Starter plan")
      expect(message.body).to include("Upgrade to a paid plan")
      expect(message.actions).to contain_exactly(
        have_attributes(
          label: "Compare plans",
          href: admin_settings_billing_subscription_path(customer.id),
          primary: true
        )
      )
      expect(message.dismissal.label).to eq("Dismiss upgrade notice")
      expect(message.dismissal.ttl).to eq(7.days)
    end

    it "falls back to the free plan name when the prompt has no plan name" do
      stub_prompt(prompt_for(plan_name: nil))
      expect(described_class.messages(context_for).first.title).to eq("Your account is on the Free plan")
    end
  end

  describe "unpaid invoice" do
    let(:invoice_id) { 42 }

    it "emits a warning with Pay invoice when a single invoice is unpaid" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :settle, plan_name: "Pro", invoice_count: 1,
        invoice_id: invoice_id, invoice_number: "INV-1001",
        outstanding: [ { currency: "USD", total_cents: 2900 } ], overdue: false
      ))
      message = described_class.messages(context_for).first

      expect(message.key).to eq("billing_purchase_prompt-unpaid_invoice")
      expect(message.severity).to eq(:warning)
      expect(message.title).to eq("Invoice INV-1001 is awaiting payment")
      expect(message).not_to be_dismissible
      expect(message.actions).to contain_exactly(
        have_attributes(
          label: "Pay invoice",
          href: admin_settings_billing_invoice_path(customer.id, invoice_id),
          primary: true
        )
      )
    end

    it "joins outstanding amounts and points at the invoices index for several invoices" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :settle, plan_name: "Pro", invoice_count: 2,
        outstanding: [
          { currency: "USD", total_cents: 2900 },
          { currency: "CNY", total_cents: 19900 }
        ]
      ))
      message = described_class.messages(context_for).first
      usd = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(2900, "USD"), currency: "USD")
      cny = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(19900, "CNY"), currency: "CNY")

      expect(message.title).to eq("2 invoices are awaiting payment")
      expect(message.body).to include([ usd, cny ].to_sentence)
      expect(message.actions.first).to have_attributes(
        label: "View invoices",
        href: admin_settings_billing_invoices_path(customer.id)
      )
    end

    it "uses critical severity and the overdue title when the invoice is overdue" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :settle, invoice_count: 1, invoice_id: invoice_id,
        invoice_number: "INV-1001", outstanding: [ { currency: "USD", total_cents: 2900 } ], overdue: true
      ))
      message = described_class.messages(context_for).first

      expect(message.severity).to eq(:critical)
      expect(message.title).to eq("Invoice INV-1001 is past due")
    end

    it "uses the multiple overdue title when several invoices are overdue" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :settle, invoice_count: 3,
        outstanding: [ { currency: "USD", total_cents: 9900 } ], overdue: true
      ))
      expect(described_class.messages(context_for).first.title).to eq("3 invoices are past due")
    end

    it "renders the keep_access body with a formatted deadline" do
      deadline = Time.zone.local(2026, 3, 15, 12, 0, 0)
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :keep_access, plan_name: "Pro", invoice_count: 1,
        invoice_id: invoice_id, invoice_number: "INV-1001",
        outstanding: [ { currency: "USD", total_cents: 2900 } ], access_deadline: deadline
      ))
      amount = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(2900, "USD"), currency: "USD")

      expect(described_class.messages(context_for).first.body)
        .to eq("Pay #{amount} by #{I18n.l(deadline.to_date, format: :long)} to keep Pro active. After that date, your account moves to the free plan.")
    end

    it "renders the activate body" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :activate, plan_name: "Pro", invoice_count: 1,
        invoice_id: invoice_id, invoice_number: "INV-1001",
        outstanding: [ { currency: "USD", total_cents: 2900 } ]
      ))
      amount = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(2900, "USD"), currency: "USD")

      expect(described_class.messages(context_for).first.body)
        .to eq("Pay #{amount} to activate Pro. Your new plan limits take effect once payment is confirmed.")
    end

    it "renders the settle body" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :settle, plan_name: "Pro", invoice_count: 1,
        invoice_id: invoice_id, invoice_number: "INV-1001",
        outstanding: [ { currency: "USD", total_cents: 2900 } ]
      ))
      amount = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(2900, "USD"), currency: "USD")

      expect(described_class.messages(context_for).first.body)
        .to eq("Your account has an outstanding balance of #{amount}. Pay now to avoid service interruption.")
    end

    it "falls back to the subscription copy when the prompt has no plan name" do
      stub_prompt(prompt_for(
        kind: :unpaid_invoice, reason: :activate, plan_name: nil, invoice_count: 1,
        invoice_id: invoice_id, invoice_number: "INV-1001",
        outstanding: [ { currency: "USD", total_cents: 2900 } ]
      ))
      expect(described_class.messages(context_for).first.body).to include("your subscription")
    end
  end

  it "renders the Chinese free-plan copy" do
    stub_prompt(prompt_for(plan_name: nil))
    I18n.with_locale(:"zh-CN") do
      message = described_class.messages(context_for).first

      expect(message.title).to eq("您的账户当前使用免费版套餐")
      expect(message.body).to eq("升级至付费套餐即可提升资源上限，现有数据与设置将完整保留。")
      expect(message.dismissal.label).to eq("关闭升级提示")
    end
  end

  it "renders the Chinese overdue invoice copy" do
    stub_prompt(prompt_for(
      kind: :unpaid_invoice, reason: :settle, plan_name: "Pro", invoice_count: 3,
      outstanding: [ { currency: "USD", total_cents: 9900 } ], overdue: true
    ))
    I18n.with_locale(:"zh-CN") do
      message = described_class.messages(context_for).first
      amount = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(9900, "USD"), currency: "USD")

      expect(message.title).to eq("3 张发票已逾期")
      expect(message.body).to eq("您的账户尚有 #{amount} 未结清，请及时支付，以免服务中断。")
    end
  end
end
