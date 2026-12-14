# frozen_string_literal: true

require "rails_helper"

RSpec.describe FeatureModules::Enablement, :app_cache do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }
  let!(:assigned) { enable_module!("cache_assigned", customer) }
  let!(:suspended) do
    create(:feature_module, key: "cache_suspended").tap do |mod|
      ensure_customer_feature_module(customer, mod, status: :suspended)
    end
  end
  let!(:required) { create(:feature_module, key: "cache_required", required: true) }
  let!(:inactive) do
    create(:feature_module, :inactive, key: "cache_inactive").tap do |mod|
      ensure_customer_feature_module(customer, mod, status: :active, configuration: { "mode" => "x" }.to_json)
    end
  end

  def enablement(customer_id = customer.id) = described_class.for(customer_id)

  it "matches the enabled and available scopes" do
    expect(enablement.enabled_keys).to match_array(FeatureModules::Module.enabled_for_customer(customer.id).pluck(:key))
    expect(enablement.available_keys).to match_array(FeatureModules::Module.available_for_customer(customer.id).pluck(:key))
    expect(enablement.enabled?("cache_assigned")).to be(true)
    expect(enablement.enabled?(:cache_suspended)).to be(false)
    expect(enablement.enabled?("cache_inactive")).to be(false)
    expect(enablement.available_keys).to include("cache_required")
    expect(enablement.available_keys).not_to include("cache_suspended", "cache_inactive")
  end

  it "returns the assignment whatever the module's platform status" do
    expect(enablement.assignment("cache_inactive")).to have_attributes(active?: true, configuration: { "mode" => "x" })
    expect(enablement.assignment("cache_suspended").active?).to be(false)
    expect(enablement.assignment("cache_required")).to be_nil
    expect(enablement.assignment("no_such_module")).to be_nil
  end

  it "answers from the cache without querying once warm" do
    enablement.enabled_keys
    expect(count_queries { [enablement.enabled_keys, enablement.available_keys, enablement.assignment("cache_assigned")] }).to eq(0)
  end

  it "treats a blank customer as having no assignments" do
    expect(enablement(nil).enabled_keys).to be_empty
    expect(enablement("").available_keys).to include("cache_required")
    expect(FeatureModules::Module.enabled?(key: "cache_assigned", customer_id: nil)).to be(false)
  end

  it "sees a customer's assignment change on the next read" do
    enablement.enabled_keys
    FeatureModules::CustomerAssignment.find_by!(customer: customer, feature_module: assigned).update!(status: :suspended)
    expect(enablement.enabled?("cache_assigned")).to be(false)

    ensure_customer_feature_module(customer, suspended, status: :active)
    expect(enablement.enabled?("cache_suspended")).to be(true)
  end

  it "sees platform module changes on the next read" do
    enablement.enabled_keys
    assigned.update!(status: :inactive)
    expect(enablement.enabled?("cache_assigned")).to be(false)

    created = enable_module!("cache_created", customer)
    expect(enablement.enabled?("cache_created")).to be(true)

    created.destroy!
    expect(enablement.enabled?("cache_created")).to be(false)
  end

  it "keeps tenants apart" do
    enable_module!("cache_other", other)
    enablement(other.id).enabled_keys
    enablement.enabled_keys

    expect(Rails.cache.exist?("app_cache/v1/customer/#{customer.id}/feature_modules")).to be(true)
    expect(Rails.cache.exist?("app_cache/v1/customer/#{other.id}/feature_modules")).to be(true)

    expect(enablement.enabled?("cache_other")).to be(false)
    expect(enablement(other.id).enabled?("cache_assigned")).to be(false)

    FeatureModules::CustomerAssignment.find_by!(customer: customer, feature_module: assigned).update!(status: :suspended)
    expect(count_queries { enablement(other.id).enabled_keys }).to eq(0)
  end

  it "reads its own write inside the transaction and drops it after a rollback" do
    assignment = FeatureModules::CustomerAssignment.find_by!(customer: customer, feature_module: assigned)
    enablement.enabled_keys

    ActiveRecord::Base.transaction do
      assignment.update!(status: :suspended)
      expect(enablement.enabled?("cache_assigned")).to be(false)
      raise ActiveRecord::Rollback
    end

    expect(enablement.enabled?("cache_assigned")).to be(true)
  end

  it "refreshes the authentication settings after a configuration merge" do
    auth = find_or_create_feature_module!("authentication")
    row = ensure_customer_feature_module(customer, auth, status: :active, configuration: { "allow_registration" => false }.to_json)
    expect(Authentication::Settings.for(customer.id).signup_enabled?).to be(false)

    row.merge_configuration!("allow_registration" => true)
    expect(Authentication::Settings.for(customer.id).signup_enabled?).to be(true)
  end

  it "expires purged customers after commit" do
    key = [*AppCache.customer(other.id).prefix, described_class::CACHE_KEY]
    enablement(other.id).enabled_keys
    expect(Rails.cache.exist?(key)).to be(true)

    other.soft_delete
    expect(Customers::Purge.call(customers: [other]).customer_ids).to eq([other.id])
    expect(Rails.cache.exist?(key)).to be(false)
  end
end
