# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Entitlements do
  describe "#free?" do
    def free?(customer) = described_class.for(customer: customer).free?

    it "is free on the Starter fallback before the platform configures billing" do
      expect(free?(create(:customer))).to be(true)
    end

    it "is free on the platform's default free plan" do
      create(:billing_plan, :default_plan)

      expect(free?(create(:customer))).to be(true)
    end

    it "is free on a subscription to a plan that costs nothing" do
      subscription = create(:billing_subscription, plan: create(:billing_plan, :free), amount_cents: 0)

      expect(free?(subscription.customer)).to be(true)
    end

    it "is not free on a paid subscription, during its trial or its grace period" do
      [create(:billing_subscription), create(:billing_subscription, :trialing),
       create(:billing_subscription, current_period_end: 1.day.ago)].each do |subscription|
        expect(free?(subscription.customer)).to be(false)
      end
    end

    it "is not free for the platform owner's customer" do
      expect(free?(build(:customer, id: Authentication::User::PLATFORM_CUSTOMER_ID))).to be(false)
    end
  end
end
