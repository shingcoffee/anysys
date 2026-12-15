# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Quota::Guard do
  let(:customer) { create(:customer) }

  it "refuses a write that would take usage past the limit" do
    set_free_plan_limits("domain" => 1)
    expect(described_class.check(customer: customer, item_key: "domain")).to be_allowed
    create(:entity_domain, customer: customer)

    guard = described_class.check(customer: customer, item_key: "domain")
    expect(guard).not_to be_allowed
    expect(guard.message).to eq(I18n.t("comp_billing.quota.limit_reached", limit: 1, label: "Domains"))
  end

  it "checks a bulk write against the remaining capacity" do
    set_free_plan_limits("website_page" => 3)
    expect(described_class.check(customer: customer, item_key: "website_page", by: 3)).to be_allowed
    expect(described_class.check(customer: customer, item_key: "website_page", by: 4)).not_to be_allowed
  end

  it "words a monthly refusal as a monthly limit" do
    set_free_plan_limits("email" => 0)
    expect(described_class.check(customer: customer, item_key: "email").message)
      .to eq(I18n.t("comp_billing.quota.limit_reached_monthly", limit: 0, label: "Emails"))
  end

  it "returns the first refusal among several quotas" do
    set_free_plan_limits("user" => 0, "member" => 10)
    guard = described_class.check_all(customer: customer, item_keys: %w[user member])
    expect(guard).to have_attributes(allowed?: false, item_key: "user")
    expect(described_class.check_all(customer: customer, item_keys: %w[member])).to have_attributes(allowed?: true, item_key: "member")
  end

  it "raises the caller's error with the refusal message" do
    set_free_plan_limits("sms" => 0)
    expect { described_class.check!(customer: customer, item_key: "sms", error: Sms::Errors::PlanLimitExceeded) }
      .to raise_error(Sms::Errors::PlanLimitExceeded, /monthly limit of 0 SMS/)
  end

  it "never limits the platform owner customer" do
    owner_customer = find_or_create_platform_owner.customer
    set_free_plan_limits("email" => 0)
    expect(described_class.check(customer: owner_customer, item_key: "email")).to be_allowed
  end
end
