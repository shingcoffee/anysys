# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Quota do
  it "uses deterministic finite Starter capacity without creating catalog or onboarding rows" do
    customer = create(:customer)
    quota = described_class.for(customer)
    before_counts = [Billing::Plan.count, Billing::Subscription.count, Billing::Settings.count, Billing::CountableItem.count]
    expect(quota.limit("website_page")).to eq(25)
    expect(quota.limit("domain")).to eq(10)
    expect(quota.limit("member")).to eq(5)
    expect(quota.allow?("website_page")).to be(true)
    expect(Billing::Quota::Guard.check(customer: customer, item_key: "website_page").allowed?).to be(true)
    expect([Billing::Plan.count, Billing::Subscription.count, Billing::Settings.count, Billing::CountableItem.count]).to eq(before_counts)
  end

  it "keeps purchased limits fixed across catalog changes and uses finite fallback after cancellation" do
    subscription = create(:billing_subscription)
    Billing::StandardPlans.seed!
    subscription.update!(plan_snapshot: subscription.plan_snapshot.merge("limits" => { "domain" => 25, "website_page" => 12, "member" => 3 }))
    quota = described_class.for(subscription.customer)
    Billing::AssignPlanLimits.call(plan: subscription.plan, limits: { "domain" => 999 })
    expect(quota.limit("domain")).to eq(25)
    Billing::Activities::CancelSubscription.call(subscription: subscription, immediately: true)
    expect(quota.limit("domain")).to eq(2)
    expect(quota.limit("website_page")).to eq(10)
    expect(quota.limit("member")).to eq(1)
  end

  it "uses bounded snapshot grace even when no renewal cron has run" do
    subscription = create(:billing_subscription, current_period_end: 1.day.ago)
    Billing::StandardPlans.seed!
    subscription.update!(plan_snapshot: subscription.plan_snapshot.merge("grace_period_days" => 2, "limits" => { "domain" => 25 }))
    Billing::Settings.current.update!(grace_period_days: 99)
    expect(Billing::Entitlements.for(customer: subscription.customer).source).to eq(:grace)
    expect(Billing::Entitlements.for(customer: subscription.customer, at: 2.days.from_now).limits["domain"]).to eq(2)
    expect(Billing::Settings.count).to eq(1)
  end

  it "never transfers the platform quota bypass to another tenant context" do
    tenant = create(:customer)
    platform = build(:customer, id: 81_721_200)
    Current.set(customer: platform) do
      expect(described_class.for(platform).limit("website_page")).to eq(-1)
      expect(described_class.for(tenant).limit("website_page")).to eq(25)
    end
  end

  it "honors an explicitly configured finite zero default instead of substituting Starter" do
    customer = create(:customer)
    configured = create(:billing_plan, :default_plan)
    Billing::AssignPlanLimits.call(plan: configured, limits: { domain: 0, website_page: 0, member: 0 })
    quota = described_class.for(customer)
    expect(quota.limit("domain")).to eq(0)
    expect(quota.limit("website_page")).to eq(0)
    expect(quota.limit("member")).to eq(0)
    expect(quota.allow?("domain")).to be(false)
  end

  it "has no limit for pages or entities" do
    expect { described_class.for(create(:customer)).usage("page") }.to raise_error(ArgumentError)
    expect(Billing::Quota::Guard.check(customer: create(:customer), item_key: "entity").allowed?).to be(true)
  end
end
