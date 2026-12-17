# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AuthorFlows do
  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:build) do
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                        blueprint: { "domain" => "Charity", "brief" => charity_brief })
  end
  let(:person_model) { EntityDefinitions::Capabilities::PERSON_MODEL }
  let!(:domain) { create(:entity_domain, customer: customer, name: "Charity") }

  def chat(text)
    lambda { |_| { outcome: :success, text: text, raw: {} } }
  end

  def review(raw)
    described_class.call(build: build, chat: chat(raw.to_json), may_ask: false)
  end

  def place(entity)
    EntityDomains::Memberships.place!(entity, domain)
    entity
  end

  def person_select(target)
    { "name" => "Donor", "name_slug" => "donor", "html_type" => "select", "owner" => true,
      "config" => { "options_source" => "entity_entries", "entity_id" => target.id.to_s, "label_field" => "name" } }
  end

  def reuse(name, entity_id)
    charity_flows.deep_dup.tap { |raw| raw["objects"].find { |object| object["name"] == name }["entity_id"] = entity_id }
  end

  before { enable_module!("authentication", customer, name: "Authentication").set_extendable_model!(person_model, true) }

  it "refuses a guest step picking a reused entity that has a launched public page" do
    gift = place(create(:entity, customer: customer, name: "Gift"))
    create(:page, :launched, :public_only, customer: customer, entity: gift)
    flows = charity_flows.deep_dup
    flows["objects"] << { "name" => "Gift", "purpose" => "An earlier visitor gift.", "entity_id" => gift.id }
    flows["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"].first["fields"] << "Gift"

    expect(review(flows).errors).to include(
      "Journey give_donation step gift: visitors would see every Gift record in the Gift list; a public step picks only records staff keep, such as a catalog."
    )
  end

  it "refuses picking a reused owned entity" do
    donor = place(create(:entity, customer: customer, name: "Donor", extended_model: person_model,
                                  property_schema: [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }].to_json))
    pledge = place(create(:entity, customer: customer, name: "Pledge",
                                   property_schema: [person_select(donor)].to_json))
    expect(People::Ownership.kind(pledge)).to eq(:owned)

    flows = charity_flows.deep_dup
    flows["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge.", "entity_id" => pledge.id }
    flows["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"].first["fields"] << "Pledge"

    expect(review(flows).errors).to include(
      "Journey give_donation step gift: visitors would see every Pledge record in the Pledge list; a public step picks only records staff keep, such as a catalog."
    )
  end

  it "refuses a guest step on a reused owned entity" do
    donor = place(create(:entity, customer: customer, name: "Donor", extended_model: person_model,
                                  property_schema: [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }].to_json))
    pledge = place(create(:entity, customer: customer, name: "Pledge",
                                   property_schema: [person_select(donor)].to_json))
    flows = charity_flows.deep_dup
    flows["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge.", "entity_id" => pledge.id }
    flows["journeys"] << { "key" => "public_pledge", "name" => "Pledge in public", "audience" => "public",
                           "steps" => [{ "key" => "pledge", "kind" => "create", "object" => "Pledge", "label" => "Pledge details",
                                         "fields" => ["Notes"] }] }

    expect(review(flows).errors).to include(
      "Journey public_pledge step pledge: members own Pledge records, so visitors can't save them on a public form; give visitors' records their own object."
    )
  end

  it "lets a public step pick a reused staff catalog" do
    campaign = place(create(:entity, customer: customer, name: "Campaign"))

    expect(review(reuse("Campaign", campaign.id))).to have_attributes(status: :flows)
  end

  it "does not treat another customer's public page as visitor-written" do
    campaign = place(create(:entity, customer: customer, name: "Campaign"))
    create(:page, :launched, :public_only, customer: create(:customer), entity: campaign)

    expect(review(reuse("Campaign", campaign.id))).to have_attributes(status: :flows)
  end
end
