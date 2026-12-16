# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Admin::SubscriptionDetailComponent, type: :component do
  let(:member) do
    Authentication::User.new(id: 7, email: "ada@example.com", first_name: "Ada", last_name: "Lovelace")
  end
  let(:visa) do
    Payments::PaymentMethod.new(brand: "visa", last4: "4242", psp_payment_method_id: "pm_visa")
  end
  let(:subscription) do
    Payments::Subscription.new(
      id: 1, customer_id: 99, provider: "stripe", plan_name: "Pro Monthly",
      amount: 29.99, currency: "usd", cycle: "monthly", status: "active",
      signed_at: Time.zone.parse("2026-06-01 10:00:00"),
      next_charge_at: Time.zone.parse("2026-07-21"),
      agreement_code: "acABC123", psp_agreement_id: "I-PAYPAL"
    ).tap do |s|
      allow(s).to receive(:user).and_return(member)
      s.payment_method = visa
    end
  end
  let(:order) { instance_double(Payments::Order, currency: "USD") }
  let(:payment) do
    instance_double(
      Payments::Payment,
      out_trade_no: "pay_1", amount: 29.99, status: "succeeded",
      created_at: Time.zone.parse("2026-06-01 10:05:00"), payment_order: order
    )
  end
  let(:cancel_url) { "/99/admin/modules/payments/subscriptions/1/cancellation" }
  let(:back_url) { "/99/admin/modules/payments/subscriptions" }

  def render_detail(sub: subscription, payments: [payment])
    render_inline described_class.new(
      subscription: sub, payments: payments, cancel_url: cancel_url, back_url: back_url
    )
  end

  it "summarizes the subscription and lists recent payments" do
    render_detail
    expect(page).to have_text("Ada Lovelace (ada@example.com)")
    expect(page).to have_text("Pro Monthly")
    expect(page).to have_text("Credit / Debit Card (Stripe)")
    expect(page).to have_text("Monthly")
    expect(page).to have_text("Active")
    expect(page).to have_text("I-PAYPAL")
    expect(page).to have_text("Visa •••• 4242")
    expect(page).to have_text("pay_1")
    expect(page).to have_text("Succeeded")
    expect(page).to have_link(I18n.t("common.actions.back"), href: back_url)
  end

  def subscription_with_status(status)
    Payments::Subscription.new(
      id: 1, customer_id: 99, provider: "stripe", plan_name: "Pro Monthly",
      amount: 29.99, currency: "usd", cycle: "monthly", status: status,
      signed_at: Time.zone.parse("2026-06-01 10:00:00"),
      next_charge_at: Time.zone.parse("2026-07-21")
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
  end

  %w[pending_sign active paused].each do |status|
    it "shows cancel for #{status}" do
      render_detail(sub: subscription_with_status(status))
      expect(page).to have_button("Cancel subscription")
      expect(page).to have_css("form[action='#{cancel_url}'][method='post']")
    end
  end

  %w[cancelled expired].each do |status|
    it "hides cancel for #{status}" do
      render_detail(sub: subscription_with_status(status))
      expect(page).not_to have_button("Cancel subscription")
    end
  end

  it "renders an empty payments state" do
    render_detail(payments: [])
    expect(page).to have_text("No payments yet")
  end

  it "falls back to the provider key when the gateway is unknown" do
    unknown = subscription_with_status("active")
    unknown.provider = "unknown_psp"
    render_detail(sub: unknown)
    expect(page).to have_text("unknown_psp")
  end

  it "localizes the detail in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_detail
      expect(page).to have_button(I18n.t("comp_payments.admin.subscriptions.detail.cancel"))
      expect(page).to have_text(I18n.t("comp_payments.admin.subscriptions.detail.recent_payments"))
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
