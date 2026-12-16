# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::CheckoutQuote do
  let(:customer) { create(:customer) }
  let(:plan) { create(:billing_plan, code: "starter-monthly", name: "Starter", amount_usd: 29, amount_cny: 199, trial_days: 0) }
  let(:at) { Time.zone.local(2026, 12, 16, 12) }

  before { customer.update_columns(trial_used_at: 1.day.ago) }

  def preview(**options) = described_class.preview(plan: plan, currency: "USD", customer: customer, at: at, **options)

  it "previews the full price due today and the next renewal" do
    quote = preview

    expect(quote).to have_attributes(plan_name: "Starter", interval: "monthly", currency: "USD", trial_days: 0,
                                     subtotal_cents: 2_900, discount_cents: 0, tax_cents: 0, total_cents: 2_900,
                                     renewal_cents: 2_900)
    expect(quote.renews_at).to eq(Billing::PlanChangePolicy.period_end(at, interval: "monthly"))
    expect(quote).not_to be_trial
  end

  it "adds the configured tax to what is due and to renewals" do
    Billing::Settings.current.update!(tax_rate_bps: 1_000)

    expect(preview).to have_attributes(tax_cents: 290, total_cents: 3_190, renewal_cents: 3_190)
  end

  it "discounts the first charge, and renewals only for a recurring coupon" do
    once = create(:billing_coupon, percent_off: 10)
    forever = create(:billing_coupon, :forever, percent_off: 10)
    single_cycle = create(:billing_coupon, :repeating, percent_off: 10, duration_in_cycles: 1)

    expect(preview(coupon: once)).to have_attributes(discount_cents: 290, total_cents: 2_610, renewal_cents: 2_900)
    expect(preview(coupon: forever)).to have_attributes(discount_cents: 290, total_cents: 2_610, renewal_cents: 2_610)
    expect(preview(coupon: single_cycle).renewal_cents).to eq(2_900)
  end

  it "ignores a fixed coupon in another currency" do
    coupon = create(:billing_coupon, :fixed, currency: "CNY")

    expect(preview(coupon: coupon)).to have_attributes(discount_cents: 0, total_cents: 2_900)
  end

  it "charges nothing today when the plan's trial has not been used" do
    customer.update_columns(trial_used_at: nil)
    plan.update!(trial_days: 14)

    quote = preview

    expect(quote).to be_trial
    expect(quote).to have_attributes(trial_days: 14, total_cents: 0, renewal_cents: 2_900, renews_at: at + 14.days)
  end

  it "reads an issued initial invoice as the source of truth" do
    subscription = create(:billing_subscription, customer: customer, plan: plan, currency: "USD", status: "pending")
    invoice = create(:billing_invoice, customer: customer, subscription: subscription, purpose: "initial", currency: "USD",
                     subtotal_cents: 2_900, discount_cents: 290, tax_cents: 261, total_cents: 2_871,
                     period_end: at + 1.month,
                     terms_snapshot: { "name" => "Starter", "interval" => "monthly", "tax_rate_bps" => 1_000 })

    quote = described_class.for_invoice(invoice)

    expect(quote).to have_attributes(plan_name: "Starter", subtotal_cents: 2_900, discount_cents: 290, tax_cents: 261,
                                     total_cents: 2_871, renewal_cents: 3_190, renews_at: at + 1.month, trial_days: 0)
  end
end
