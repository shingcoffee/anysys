# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::AssignPlanLimits do
  it "rejects malformed or unsupported limits" do
    plan = create(:billing_plan)
    %w[abc 1.5].each do |raw|
      expect { described_class.call(plan: plan, limits: { "domain" => raw }) }.to raise_error(ArgumentError)
    end
    %w[storage page entity].each do |key|
      expect { described_class.call(plan: plan, limits: { key => "100" }) }.to raise_error(ArgumentError)
    end
    expect(plan.plan_limits.count).to eq(0)
  end

  it "treats blank, unlimited, and any negative as unlimited" do
    plan = create(:billing_plan)
    described_class.call(plan: plan, limits: { "domain" => "unlimited", "website_page" => "-2", "member" => "" })
    expect(plan.plan_limits.find_by!(item_key: "domain").limit_value).to eq(Billing::PlanLimit::UNLIMITED)
    expect(plan.plan_limits.find_by!(item_key: "website_page").limit_value).to eq(Billing::PlanLimit::UNLIMITED)
    expect(plan.plan_limits.find_by!(item_key: "member").limit_value).to eq(Billing::PlanLimit::UNLIMITED)
  end

  it "supports an explicit paid-plan unlimited value and upserts finite limits" do
    plan = create(:billing_plan)
    described_class.call(plan: plan, limits: { "domain" => "", "website_page" => "5" })
    described_class.call(plan: plan, limits: { "website_page" => "9" })
    expect(plan.plan_limits.find_by!(item_key: "domain").limit_value).to eq(-1)
    expect(plan.plan_limits.find_by!(item_key: "website_page").limit_value).to eq(9)
    expect(plan.plan_limits.count).to eq(2)
  end
end
