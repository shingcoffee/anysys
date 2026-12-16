# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customers::Overview do
  let(:customer) { create(:customer, name: "Overview Co") }
  let(:other_customer) { create(:customer, name: "Elsewhere") }

  before do
    Authentication::User.where(customer_id: [customer.id, other_customer.id]).destroy_all
    Billing::Subscription.where(customer_id: [customer.id, other_customer.id]).delete_all
  end

  it "describes the founder, roles, administrators, and activity for one tenant only" do
    founder = create(:user, customer: customer, role: :admin, email: "founder@overview.test", created_at: 3.days.ago,
                            last_sign_in_at: 2.days.ago)
    second_admin = create(:user, customer: customer, role: :admin, created_at: 2.days.ago)
    create(:user, customer: customer, role: :member, last_sign_in_at: 1.hour.ago)
    create(:user, customer: other_customer, role: :admin, created_at: 10.days.ago, last_sign_in_at: 1.minute.ago)

    result = described_class.call(customer: customer)

    expect(result.founder).to eq(founder)
    expect(result.user_count).to eq(3)
    expect(result.admin_count).to eq(2)
    expect(result.member_count).to eq(1)
    expect(result.administrators).to eq([founder, second_admin])
    expect(result.administrator_count).to eq(2)
    expect(result.more_administrators).to eq(0)
    expect(result.last_sign_in_at).to be_within(1.second).of(1.hour.ago)
  end

  it "caps the administrator preview and counts the rest" do
    create_list(:user, described_class::ADMINISTRATOR_LIMIT + 2, customer: customer, role: :admin)

    result = described_class.call(customer: customer)

    expect(result.administrators.size).to eq(described_class::ADMINISTRATOR_LIMIT)
    expect(result.more_administrators).to eq(2)
  end

  it "prefers the live subscription over a newer ended one" do
    live = create(:billing_subscription, customer: customer, status: "active", created_at: 2.days.ago)
    create(:billing_subscription, customer: customer, status: "cancelled", created_at: 1.day.ago)
    create(:billing_subscription, customer: other_customer, status: "active")

    expect(described_class.call(customer: customer).subscription).to eq(live)
  end

  it "falls back to the latest ended subscription" do
    create(:billing_subscription, customer: customer, status: "expired", created_at: 2.days.ago)
    latest = create(:billing_subscription, customer: customer, status: "cancelled", created_at: 1.day.ago)

    expect(described_class.call(customer: customer).subscription).to eq(latest)
  end

  it "lists only active module assignments and counts the tenant's records" do
    active = create(:feature_module, name: "Alpha")
    suspended = create(:feature_module, name: "Beta")
    customer.customer_feature_modules.create!(feature_module: active, status: :active, configuration: {}.to_json)
    customer.customer_feature_modules.create!(feature_module: suspended, status: :suspended, configuration: {}.to_json)

    result = described_class.call(customer: customer)

    expect(result.enabled_modules).to include(active)
    expect(result.enabled_modules).not_to include(suspended)
    expect(result.record_count).to eq(EntityEntry.where(customer_id: customer.id).count)
  end

  it "reports an empty tenant" do
    result = described_class.call(customer: customer)

    expect(result.founder).to be_nil
    expect(result.user_count).to eq(0)
    expect(result.admin_count).to eq(0)
    expect(result.administrators).to be_empty
    expect(result.last_sign_in_at).to be_nil
    expect(result.subscription).to be_nil
  end
end
