# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Onboarding do
  it "reports missing configuration without creating settings or plans" do
    customer = create(:customer)
    expect { expect(described_class.call(customer).reason).to eq(:fallback_configuration_invalid) }
      .not_to change(Billing::Settings, :count)
    expect(Billing::Plan.count).to eq(0)
  end

  it "uses a permanent request identity and restores the caller's tenant context" do
    customer = create(:customer)
    other = create(:customer)
    Billing::StandardPlans.seed!
    Current.set(customer: other) do
      first = described_class.call(customer)
      expect(first.status).to eq(:trialing)
      expect(first.invoice).to be_nil
      Billing::Activities::CancelSubscription.call(subscription: first.subscription, immediately: true)
      expect(described_class.call(customer).status).to eq(:unchanged)
      expect(Current.customer).to eq(other)
      expect(Billing::Subscription.where(customer_id: customer.id).count).to eq(1)
    end
  end

  describe "the free-plan trial" do
    before { Billing::StandardPlans.seed! }

    let(:customer) { create(:customer) }
    let(:subscription) { Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id) }
    let(:free_limits) { Billing::StandardPlans.limits_for(Billing::StandardPlans::CATALOG.first) }

    it "starts a 7-day free trial with free limits and no invoice" do
      expect(subscription).to have_attributes(status: "trialing", amount_cents: 0)
      expect(subscription.trial_end).to be_within(1.minute).of(7.days.from_now)
      expect(subscription.invoices).to be_empty
      expect(customer.reload.trial_used_at).to be_present
      entitlements = Billing::Entitlements.for(customer: customer)
      expect(entitlements).to have_attributes(source: :trial, expires_at: subscription.trial_end)
      expect(entitlements.limits).to eq(free_limits)
    end

    it "ends at the trial end instead of renewing, leaving zero limits" do
      travel_to(subscription.trial_end + 1.minute) do
        expect(Billing::Entitlements.for(customer: customer)).to have_attributes(reason: :free_trial_ended,
          limits: Billing::Countable::Registry.keys.to_h { |key| [key, 0] })
        Current.set(customer: customer) { Billing::Renewal.prepare(subscription: subscription) }
        expect(subscription.reload.status).to eq("expired")
        expect(subscription.invoices).to be_empty
      end
    end

    it "carries on into a paid plan scheduled during the trial" do
      starter = Billing::Plan.find_by!(code: "starter-monthly")
      preview = Billing::PlanChangePolicy.preview(subscription: subscription, new_plan: starter)
      expect(preview).to include(kind: :scheduled, allowed: true)
      Current.set(customer: customer) do
        Billing::Activities::ChangePlan.call(subscription: subscription, new_plan: starter, request_key: SecureRandom.uuid)
      end
      travel_to(subscription.trial_end + 1.minute) do
        expect(Billing::PlanChangePolicy.expiration_at(subscription: subscription.reload)).to be_nil
        result = Current.set(customer: customer) { Billing::Renewal.prepare(subscription: subscription) }
        expect(result.status).to eq(:invoice_ready)
        expect(result.invoice.line_items.sum(:amount_cents)).to eq(starter.price_cents_for(subscription.currency))
      end
    end

    it "cannot be restarted by subscribing to or switching into the free plan" do
      free = Billing::Plan.find_by!(code: "free")
      Billing::Activities::CancelSubscription.call(subscription: subscription, immediately: true)
      result = Current.set(customer: customer) do
        Billing::Activities::Subscribe.call(customer: customer, plan: free, request_key: SecureRandom.uuid)
      end
      expect(result.reason).to eq(:free_trial_unavailable)
      expect(Billing::PlanChangePolicy.rejection(subscription, free, Time.current)).to eq(:free_trial_unavailable)
    end

    it "gives a customer without a subscription free limits only within the trial window" do
      Billing::Activities::CancelSubscription.call(subscription: subscription, immediately: true)
      ends_at = customer.created_at + 7.days
      expect(Billing::Entitlements.for(customer: customer)).to have_attributes(expires_at: ends_at, limits: free_limits, reason: nil)
      travel_to(ends_at + 1.second) do
        expect(Billing::Entitlements.for(customer: customer).reason).to eq(:free_trial_ended)
      end
    end
  end
end
