# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Activities::Purchase do
  let!(:free_plan) { create(:billing_plan, :default_plan, trial_days: 7) }
  let(:customer) { create(:customer) }
  let(:paid) { create(:billing_plan, code: "starter-monthly", amount_usd: 29, amount_cny: 199) }
  let(:trial) { Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id) }

  def purchase(plan: paid, request_key: SecureRandom.uuid, coupon: nil)
    described_class.call(customer: customer, plan: plan, coupon: coupon, request_key: request_key)
  end

  it "ends a running free trial and enrolls in the paid plan awaiting its initial invoice" do
    expect(trial.status).to eq("trialing")

    result = purchase

    expect(result.status).to eq(:awaiting_payment)
    expect(result.subscription).to have_attributes(status: "pending", billing_plan_id: paid.id, amount_cents: 2_900)
    expect(result.invoice.purpose).to eq("initial")
    expect(trial.reload).to have_attributes(status: "cancelled", cancel_at_period_end: false)
    expect(trial.ended_at).to be_present
    expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).live.sole).to eq(result.subscription)
  end

  it "leaves collection to the caller when asked not to collect" do
    expect(Billing::FinalizeInvoiceJob).not_to receive(:perform_later)

    result = described_class.call(customer: customer, plan: paid, request_key: SecureRandom.uuid, collect: false)

    expect(result.status).to eq(:awaiting_payment)
    expect(result.invoice.reload).to be_draft
  end

  it "keeps the free plan's access while the purchase awaits payment" do
    purchase
    expect(Billing::Entitlements.for(customer: customer).limits).to eq(Billing::Entitlements.fallback(customer: customer).limits)
    expect(Billing::Entitlements.for(customer: customer).reason).to be_nil
  end

  it "drops a change the trial had scheduled for its end" do
    change = Billing::Activities::ChangePlan.call(subscription: trial, new_plan: paid, request_key: SecureRandom.uuid).plan_change
    expect(change.status).to eq("scheduled")

    expect(purchase.status).to eq(:awaiting_payment)
    expect(change.reload.status).to eq("cancelled")
  end

  it "subscribes directly once the free trial has lapsed" do
    trial
    travel 8.days do
      result = purchase
      expect(result.status).to eq(:awaiting_payment)
      expect(result.subscription.status).to eq("pending")
    end
  end

  it "leaves a paid subscription alone" do
    trial.update!(billing_plan_id: paid.id, status: "active", amount_cents: 2_900, trial_end: nil,
      plan_snapshot: Billing::PlanChangePolicy.snapshot(plan: paid, currency: "USD"))
    pro = create(:billing_plan, code: "pro-monthly", amount_usd: 99, amount_cny: 699)

    result = purchase(plan: pro)

    expect(result).to have_attributes(status: :unchanged, reason: :live_subscription_exists)
    expect(trial.reload.status).to eq("active")
  end

  it "rolls the trial back when the enrollment is refused" do
    result = purchase(plan: free_plan)

    expect(result).to have_attributes(status: :invalid, reason: :free_trial_unavailable)
    expect(trial.reload.status).to eq("trialing")
    expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).count).to eq(1)
  end

  it "replays a submitted request without ending anything again" do
    key = SecureRandom.uuid
    first = purchase(request_key: key)

    replay = purchase(request_key: key)

    expect(replay).to have_attributes(status: :unchanged, reason: :request_replayed, subscription: first.subscription)
    expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).count).to eq(2)
  end
end
