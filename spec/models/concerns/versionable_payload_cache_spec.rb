# frozen_string_literal: true

require "rails_helper"

RSpec.describe Versionable, "cached head payloads", :app_cache, type: :model do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }

  after { Current.reset }

  def description_of(id, as: nil)
    Current.with_customer(as) { Entity.find(id).description }
  end

  it "hydrates a global head without version queries once warm" do
    entity = create(:entity, customer: customer, description: "first")
    expect(description_of(entity.id)).to eq("first")

    loaded = Entity.find(entity.id)
    expect(count_queries { loaded.description }).to eq(0)
  end

  it "serves the new head after an edit" do
    entity = create(:entity, customer: customer, description: "first")
    description_of(entity.id)

    Entity.find(entity.id).update!(description: "second")
    expect(description_of(entity.id)).to eq("second")
  end

  it "caches a customer's definitions under that customer's prefix and shared defaults under the platform's" do
    owned = create(:entity, customer: customer, description: "owned")
    shared = create(:entity, :shared, description: "global")
    Current.with_customer(customer) { Entity.find(shared.id).update!(description: "override") }
    override_version_id = EntityVersion.where(entity_id: shared.id, customer_id: customer.id).order(:id).last.id

    description_of(owned.id)
    description_of(shared.id)
    description_of(shared.id, as: customer)

    expect(Rails.cache.exist?("app_cache/v1/customer/#{customer.id}/version_payloads/entity_versions/#{owned.current_version_id}")).to be(true)
    expect(Rails.cache.exist?("app_cache/v1/customer/#{customer.id}/version_payloads/entity_versions/#{override_version_id}")).to be(true)
    expect(Rails.cache.exist?("app_cache/v1/platform/version_payloads/entity_versions/#{shared.current_version_id}")).to be(true)
    expect(Rails.cache.exist?("app_cache/v1/platform/version_payloads/entity_versions/#{owned.current_version_id}")).to be(false)
  end

  it "keeps a customer's override apart from the cached global head" do
    shared = create(:entity, :shared, description: "global")
    expect(description_of(shared.id)).to eq("global")

    Current.with_customer(customer) { Entity.find(shared.id).update!(description: "override") }

    expect(description_of(shared.id, as: customer)).to eq("override")
    expect(description_of(shared.id, as: other)).to eq("global")
    expect(description_of(shared.id)).to eq("global")
  end

  it "serves a draft flowchart head revised in place" do
    flowchart = create(:flowchart, customer: customer)
    head_id = flowchart.current_version_id
    first_label = ->(id) { Flowchart.find(id).configuration_json["elements"].first["label"] }
    expect(first_label.call(flowchart.id)).to eq("Start")

    record = Flowchart.find(flowchart.id)
    configuration = record.configuration_json.deep_dup
    configuration["elements"].first["label"] = "Begin"
    record.update!(configuration: configuration.to_json)

    expect(record.reload.current_version_id).to eq(head_id)
    expect(first_label.call(flowchart.id)).to eq("Begin")
  end

  it "shows tenants a shared flowchart's launched version while the global head is a newer draft" do
    flowchart = create(:flowchart, :shared_type)
    flowchart.launch!
    first_label = ->(as) { Current.with_customer(as) { Flowchart.find(flowchart.id).configuration_json["elements"].first["label"] } }
    expect(first_label.call(customer)).to eq("Start")

    record = Flowchart.find(flowchart.id)
    configuration = record.configuration_json.deep_dup
    configuration["elements"].first["label"] = "Draft"
    record.update!(configuration: configuration.to_json)

    expect(record.reload.current_version_id).not_to eq(record.launched_version_id)
    expect(first_label.call(nil)).to eq("Draft")
    expect(first_label.call(customer)).to eq("Start")
  end

  it "reads an unsaved version's content directly" do
    entity = create(:entity, customer: customer, description: "first")
    version = entity.current_version
    version.payload
    version.content = EntityDefinitionContent.new(payload: { "description" => "draft" }.to_json)

    expect(JSON.parse(version.payload)).to include("description" => "draft")
  end
end
