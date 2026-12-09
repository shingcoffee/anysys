# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::Sources::Journeys do
  include JourneyPageHelpers

  let(:customer) { create(:customer) }
  let(:domain) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:entity) do
    create(:entity, customer: customer, name: "Enrolment",
                    property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
  end

  describe "metadata" do
    it_behaves_like "member source metadata", key: :journeys, editable: true, position: 25

    it { expect(described_class.name).to eq("Journeys") }
    it { expect(described_class.description).to eq("Launched journeys members can start.") }
  end

  def member_page(action_key, **attributes)
    journey_page(entity, action_key: action_key, fields: [journey_text_field("title")],
                         audience_admin: false, audience_member: true, **attributes)
  end

  def create_journey(key, steps, status: :launched, audiences: %w[member], **attributes)
    create(:journey, customer: customer, entity_domain: domain, key: key, name: key.humanize, status: status,
                     visible_audiences: audiences, definition: { "steps" => steps }.to_json, **attributes)
  end

  def member_journey(key, first:, **attributes)
    create_journey(key, [{ "key" => "start", "kind" => "create", "action_key" => first },
                         { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "start" } }], **attributes)
  end

  describe "#surfaces" do
    subject(:surfaces) { described_class.new(customer: customer).surfaces }

    it "lists a launched member journey that opens on a page, linking to that page and on by default" do
      page = member_page("enrol_choose")
      journey = member_journey("enrol", first: "enrol_choose", name: "Enrol on a course")

      expect(surfaces.size).to eq(1)
      expect(surfaces.first).to be_a(Member::Sources::BuiltinSurface)
      expect(surfaces.first).to have_attributes(key: :"journey_#{journey.id}", label: "Enrol on a course",
                                                icon: :document_text, path_seg: "pages/#{page.id}",
                                                domain_id: domain.id)
      expect(surfaces.first.default_enabled?).to be(true)
    end

    it "orders journeys by domain name, then the domain's journey order, after the core pages" do
      billing = create(:entity_domain, customer: customer, name: "Billing")
      %w[a_first a_second b_first].each { |key| member_page(key) }
      paid = member_journey("pay", first: "b_first", entity_domain: billing)
      second = member_journey("second", first: "a_second", position: 2)
      first = member_journey("first", first: "a_first", position: 1)

      expect(surfaces.map(&:key)).to eq([first, second, paid].map { |journey| :"journey_#{journey.id}" })
      positions = surfaces.map(&:default_position_or_default)
      expect(positions).to eq(positions.sort)
      expect(positions.min).to be > Member::Sources::Builtin::ENTRIES.map { |entry| entry[:default_position] }.max
    end

    it "leaves out drafts and journeys members can't see" do
      %w[draft_first admin_first public_first].each { |key| member_page(key) }
      member_journey("drafted", first: "draft_first", status: :draft)
      member_journey("staff", first: "admin_first", audiences: %w[admin])
      member_journey("visitors", first: "public_first", audiences: %w[public])

      expect(surfaces).to be_empty
    end

    it "leaves out journeys that start from a record or a user account, which open elsewhere" do
      member_page("edit_enrolment")
      member_page("account_details")
      create_journey("from_record", [
        { "key" => "record", "kind" => "record", "entity_id" => entity.id.to_s },
        { "key" => "edit", "kind" => "update", "action_key" => "edit_enrolment", "record" => "record" },
        { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "record" } }
      ])
      create_journey("with_account", [
        { "key" => "user", "kind" => "user" },
        { "key" => "details", "kind" => "create", "action_key" => "account_details" },
        { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "details" } }
      ])

      expect(surfaces).to be_empty
    end

    it "leaves out a journey whose first page members can't open" do
      journey_page(entity, action_key: "staff_form", fields: [journey_text_field("title")])
      member_page("taken_offline").take_offline!
      member_journey("staff_page", first: "staff_form")
      member_journey("offline", first: "taken_offline")
      member_journey("missing", first: "nowhere")

      expect(surfaces).to be_empty
    end

    it "ignores another tenant's member journeys" do
      other = create(:customer)
      other_entity = create(:entity, customer: other, property_schema: entity.property_schema)
      Current.set(customer: other) do
        create(:page, customer: other, entity: other_entity, launched: true, action_key: "enrol_choose",
                      audience_admin: false, audience_member: true)
      end
      create(:journey, :launched, customer: other, key: "enrol", visible_audiences: %w[member],
                                  definition: { "steps" => [{ "key" => "start", "kind" => "create", "action_key" => "enrol_choose" },
                                                            { "key" => "finish", "kind" => "finish",
                                                              "target" => { "kind" => "record", "step" => "start" } }] }.to_json)

      expect(surfaces).to be_empty
    end
  end

  describe ".step_keys" do
    it "collects the page steps of every member journey, draft or launched, and nothing else" do
      create_journey("walk", [
        { "key" => "start", "kind" => "create", "action_key" => "walk_start" },
        { "key" => "more", "kind" => "update", "action_key" => "walk_more", "record" => "start" },
        { "key" => "finish", "kind" => "finish", "target" => { "kind" => "page", "action_key" => "after_walk" } }
      ])
      member_journey("drafted", first: "draft_start", status: :draft)
      member_journey("staff", first: "staff_start", audiences: %w[admin])

      expect(described_class.step_keys(customer)).to contain_exactly("walk_start", "walk_more", "draft_start")
    end
  end
end
