# frozen_string_literal: true

# Customers without a live subscription use the default free plan's limits.
module BillingLimitHelpers
  def set_free_plan_limits(limits)
    plan = Billing::Plan.default_plan || FactoryBot.create(:billing_plan, :default_plan)
    Billing::AssignPlanLimits.call(plan: plan, limits: limits)
  end
end

RSpec.configure { |config| config.include BillingLimitHelpers }
