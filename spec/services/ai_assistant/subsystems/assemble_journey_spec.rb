# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AssembleJourney do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let!(:domain) { create(:entity_domain, customer: customer, name: "Club Venues") }
  let(:raw_flows) { AiAssistant::Subsystems::Flows.schema["examples"].first.deep_dup }
  let(:flows) { AiAssistant::Subsystems::Flows.new(raw_flows) }
  let(:sign_in) { "self_signup" }
  let(:brief) { AiAssistant::Subsystems::Brief.new(venue_brief("people" => [{ "name" => "Member", "audience" => "member", "sign_in" => sign_in }])) }
  let(:statuses) do
    { "source" => "static", "values" => [{ "label" => "Requested", "default" => true }, { "label" => "Approved" },
                                         { "label" => "Declined" }, { "label" => "Paid" }] }
  end
  let(:lifecycle) do
    { "transitions" => [{ "from" => "Requested", "to" => "Approved", "by" => ["admin"] },
                        { "from" => "Requested", "to" => "Declined", "by" => ["admin"] },
                        { "from" => "Approved", "to" => "Paid", "by" => ["system"] }] }
  end
  let(:status_rules) { {} }
  let(:entities) do
    input = { "domain" => domain.name, "entities" => [
      { "ref" => "member", "name" => "Member", "extends" => EntityDefinitions::Capabilities::PERSON_MODEL,
        "attributes" => [{ "name" => "Phone", "html_type" => "tel" }] },
      { "ref" => "venue", "name" => "Venue", "attributes" => [{ "name" => "Venue name", "html_type" => "text", "rules" => [{ "type" => "presence" }] }] },
      { "ref" => "booking", "name" => "Booking", "attributes" => [
        { "name" => "Venue", "html_type" => "select", "options" => { "source" => "entity_entries", "entity_ref" => "venue", "label_field" => "venue_name" },
          "rules" => [{ "type" => "presence" }] },
        { "name" => "Member", "html_type" => "select", "owner" => true,
          "options" => { "source" => "entity_entries", "entity_ref" => "member", "label_field" => "phone" } },
        { "name" => "Booking date", "html_type" => "date" },
        { "name" => "Number of guests", "html_type" => "number" },
        { "name" => "Review notes", "html_type" => "textarea" },
        { "name" => "Booking status", "html_type" => "select", "options" => statuses, "lifecycle" => lifecycle }.merge(status_rules)
      ] }
    ] }
    ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
    outcome = Operations::Activities::Execute.call(operation: "create_entity", context: ctx, input: input)
    raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

    outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
  end

  before do
    enable_module!("authentication", customer, name: "Authentication")
      .set_extendable_model!(EntityDefinitions::Capabilities::PERSON_MODEL, true)
  end

  def assemble(key, built: {})
    described_class.call(customer: customer, domain: domain, flows: flows, brief: brief, journey: flows.journey(key),
                         entities: entities, built: built).tap { |result| expect(result.errors).to eq([]) }
  end

  def steps(result) = result.journey.steps_definition.steps.to_h { |step| [step.key, step] }
  def page(result, step) = Page.find(result.pages.fetch(step))

  it "leaves the owner reference off a member's page and sends a sign-up on to the member journey" do
    booking = assemble("request_booking")
    signup = assemble("member_signup", built: { "request_booking" => { "first_action_key" => booking.first_action_key } })

    request = page(booking, "booking")
    expect(request.visible_audiences).to eq(["member"])
    expect(request.input_fields.map { |field| field["property_slug"] }).to include("venue", "booking_date", "number_of_guests")
    expect(request.input_fields.map { |field| field["property_slug"] }).not_to include("member", "booking_status", "review_notes")

    expect(page(signup, "member").flowchart).to eq(Flowcharts::SignUpPageFlowchart.for_customer(customer))
    expect(steps(signup).fetch("finish").target).to eq("kind" => "page", "action_key" => booking.first_action_key)
    expect(Journeys::LaunchChecks.new(booking.journey).errors).to eq([])
  end

  it "stores journey presentation copy on the sign-up page and keeps the page name" do
    booking = assemble("request_booking")
    signup = assemble("member_signup", built: { "request_booking" => { "first_action_key" => booking.first_action_key } })
    member_page = page(signup, "member")
    stored = member_page.configuration_json["presentation"]
    phone = member_page.input_fields.find { |field| field["property_slug"] == "phone" }

    expect(member_page.name).to eq("Join the club: Your details")
    expect(stored["skeleton"]).to eq("auto")
    expect(stored["eyebrow"]).to eq("Join the club")
    expect(stored["title"]).to eq("Your details")
    expect(stored["subtitle"]).to eq("Join in a minute, then book a venue.")
    expect(stored["highlights"].first).to include("icon" => "calendar", "title" => "Book the club's venues")
    expect(stored["note"]).to eq("We never share your email.")
    expect(phone["placeholder"]).to eq("Mobile number")
    expect(phone["help_text"]).to eq("Staff call this number about your bookings.")
  end

  it "starts a member's journey from their own approved bookings and edits that record" do
    result = assemble("pay_booking")
    record = steps(result).fetch("record")
    status = Entities::Lifecycle.find(Entity.find(entities["Booking"]["id"]), "booking_status")

    expect(record.kind).to eq("record")
    expect(record.when).to eq("field" => "booking_status", "in" => [status.states.second])
    expect(steps(result).fetch("payment").record).to eq("record")
    expect(page(result, "payment").submission_modes).to eq(%w[update])
    expect(Journeys::LaunchChecks.new(result.journey).errors).to eq([])
  end

  it "heads a step that only confirms the payment with its label, and asks for nothing" do
    payment = page(assemble("pay_booking"), "payment")

    expect(payment).to be_launched
    expect(payment.input_fields).to eq([])
    expect(payment.fields).to contain_exactly(include("field_type" => "section", "property_type" => "layout", "label" => "Review and pay"))
  end

  it "offers the reviewer only the states the step lets them pick, and asks them to pick one" do
    status = page(assemble("review_booking"), "review").input_fields.find { |field| field["property_slug"] == "booking_status" }

    expect(status["options"].map { |option| option["label"] }).to eq(%w[Approved Declined])
    expect(status["required"]).to be(true)
  end

  it "lines the journeys up the way the flows list them, after the domain's earlier ones" do
    earlier = create(:journey, customer: customer, entity_domain: domain, key: "walk_in")
    booking = assemble("request_booking")
    signup = assemble("member_signup", built: { "request_booking" => { "id" => booking.journey.id, "first_action_key" => booking.first_action_key } })

    expect(Journey.where(entity_domain: domain).in_order).to eq([earlier, signup.journey, booking.journey])
  end

  context "when staff add a record whose status is required" do
    let(:status_rules) { { "rules" => [{ "type" => "presence" }] } }
    let(:raw_flows) do
      AiAssistant::Subsystems::Flows.schema["examples"].first.deep_dup.tap do |example|
        example["journeys"].find { |journey| journey["key"] == "request_booking" }["audience"] = "admin"
      end
    end

    it "leaves the status off the new record's page, which starts it at its initial state" do
      booking = page(assemble("request_booking"), "booking")
      slugs = booking.input_fields.map { |field| field["property_slug"] }

      expect(booking).to be_launched
      expect(slugs).to include("venue", "booking_date")
      expect(slugs).not_to include("booking_status")
    end
  end

  it "keeps the journey's description" do
    expect(assemble("request_booking").journey.description).to eq("Members request a venue for a date; the bookings team is told.")
  end

  context "when the journey's key is taken" do
    let(:other_domain) { create(:entity_domain, customer: customer, name: "Wholesale") }

    def take(key, domain) = create(:journey, customer: customer, entity_domain: domain, key: key)

    it "puts this domain's name before a key another domain's journey has" do
      take("request_booking", other_domain)
      result = assemble("request_booking")

      expect(result.journey.key).to eq("club_venues_request_booking")
      expect(result.first_action_key).to eq("club_venues_request_booking_booking")
    end

    it "numbers a key a journey of this domain already has" do
      take("request_booking", domain)

      expect(assemble("request_booking").journey.key).to eq("request_booking_2")
    end

    it "numbers the domain's key when that is taken too" do
      take("request_booking", other_domain)
      take("club_venues_request_booking", other_domain)

      expect(assemble("request_booking").journey.key).to eq("club_venues_request_booking_2")
    end

    it "numbers the key when the domain's name gives no usable prefix" do
      domain.update!(name: "场地预订")
      take("request_booking", other_domain)

      expect(assemble("request_booking").journey.key).to eq("request_booking_2")
    end

    context "with the longest key flows allow" do
      let(:long_key) { "request_a_venue_booking_for_a_club_night" }
      let(:raw_flows) do
        AiAssistant::Subsystems::Flows.schema["examples"].first.deep_dup.tap do |example|
          example["journeys"].find { |journey| journey["key"] == "request_booking" }["key"] = long_key
        end
      end

      it "numbers it, and keeps the journey and page keys valid" do
        take(long_key, other_domain)
        result = assemble(long_key)

        expect(result.journey.key).to eq("#{long_key}_2")
        expect(result.first_action_key).to eq("#{long_key}_2_booking")
        expect(result.first_action_key).to match(PageVisibility::ACTION_KEY)
      end
    end
  end

  context "when an earlier step's processing may leave a later one out" do
    let(:raw_flows) do
      example = AiAssistant::Subsystems::Flows.schema["examples"].first.deep_dup
      review = example["journeys"].find { |journey| journey["key"] == "review_booking" }
      review["steps"] << { "key" => "notes", "kind" => "update", "object" => "Booking", "label" => "Review notes", "edits" => "start",
                           "fields" => ["Review notes"], "skip" => { "by" => "review", "when" => "the booking was declined" } }
      example
    end

    it "marks that step as one processing may skip" do
      result = assemble("review_booking")

      expect(steps(result).fetch("notes")).to be_conditional
      expect(steps(result).fetch("review")).not_to be_conditional
      expect(result.journey.steps_definition).to be_valid
    end
  end

  context "when staff create the people's accounts" do
    let(:sign_in) { "staff_created" }
    let(:raw_flows) do
      example = AiAssistant::Subsystems::Flows.schema["examples"].first.deep_dup
      example["journeys"] = [{ "key" => "add_member", "name" => "Add a member", "audience" => "admin",
                               "steps" => [{ "key" => "member", "kind" => "create", "object" => "Member", "label" => "Member", "fields" => ["Phone"] }] }]
      example
    end

    it "opens with the account the next page's person record is saved for" do
      result = assemble("add_member")

      expect(result.journey.steps_definition.steps.map(&:kind)).to eq(%w[user create finish])
      expect(Journeys::LaunchChecks.new(result.journey).errors).to eq([])
    end
  end

  it "builds nothing when a step's rows have no reference to the record they belong to" do
    raw_flows["journeys"] << { "key" => "add_venues", "name" => "Add venues", "audience" => "admin",
                               "steps" => [{ "key" => "booking", "kind" => "create", "object" => "Booking", "label" => "Booking", "fields" => ["Booking date"] },
                                           { "key" => "venues", "kind" => "add", "object" => "Venue", "label" => "Venues", "parent" => "booking", "fields" => ["Venue name"] }] }
    entities

    expect do
      result = described_class.call(customer: customer, domain: domain, flows: flows, brief: brief, journey: flows.journey("add_venues"),
                                    entities: entities, built: {})
      expect(result.ok).to be(false)
      expect(result.errors).to eq([I18n.t("ai_assistant.subsystems.build.link_missing", name: "Venues")])
    end.not_to change(Page, :count)
  end

  context "with a charity where visitors give to a campaign" do
    let!(:domain) { create(:entity_domain, customer: customer, name: "Charity") }
    let(:brief) { AiAssistant::Subsystems::Brief.new(charity_brief) }
    let(:raw_flows) { charity_flows }
    let(:entities) do
      ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
      outcome = Operations::Activities::Execute.call(operation: "create_entity", context: ctx, input: charity_entities(domain: domain.name))
      raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

      outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
    end

    it "assembles a public donation page on the default processing, finishing on the gift record" do
      result = assemble("give_donation")
      gift = page(result, "gift")

      expect(gift).to be_launched
      expect(gift.visible_audiences).to eq(["public"])
      expect(gift.flowchart).to eq(Flowcharts::DefaultPageFlowchart.for_customer(customer))
      expect(gift.flowchart).not_to eq(Flowcharts::SignUpPageFlowchart.for_customer(customer))
      expect(gift.input_fields.any? { |field| Pages::FormParams.identity_field?(field) }).to be(false)
      expect(steps(result).fetch("finish").target).to eq("kind" => "record", "step" => "gift")
      expect(Journeys::LaunchChecks.new(result.journey).errors).to eq([])
    end

    context "when a required reference is not named on the guest step" do
      let(:raw_flows) do
        charity_flows.deep_dup.tap do |raw|
          raw["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"].first["fields"] =
            ["Amount", "Donor name", "Email", "Message"]
        end
      end
      let(:entities) do
        input = charity_entities(domain: domain.name)
        input["entities"].find { |row| row["name"] == "Donation" }["attributes"]
                         .find { |attribute| attribute["name"] == "Campaign" }["rules"] = [{ "type" => "presence" }]
        ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
        outcome = Operations::Activities::Execute.call(operation: "create_entity", context: ctx, input: input)
        raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

        outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
      end

      it "refuses when that reference has a launched public page, and creates no page" do
        campaign = Entity.find(entities.fetch("Campaign").fetch("id"))
        create(:page, :launched, :public_only, customer: customer, entity: campaign)

        expect do
          result = described_class.call(customer: customer, domain: domain, flows: flows, brief: brief,
                                        journey: flows.journey("give_donation"), entities: entities, built: {})
          expect(result.ok).to be(false)
          expect(result.errors).to eq([I18n.t("journeys.generate.public_lists_records", form: "Give a donation",
                                                                                       records: campaign.display_label.presence || campaign.name)])
        end.not_to change(Page, :count)
      end

      it "still builds when that reference is a staff catalog" do
        result = assemble("give_donation")
        gift = page(result, "gift")

        expect(gift).to be_launched
        expect(gift.input_fields.map { |field| field["property_slug"] }).to include("campaign")
      end
    end

    context "when visitors add rows below the gift they just made" do
      let(:raw_flows) do
        charity_flows.deep_dup.tap do |raw|
          raw["objects"] << { "name" => "Tribute", "purpose" => "Someone a gift honours." }
          raw["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"] = [
            { "key" => "gift", "kind" => "create", "object" => "Donation", "label" => "Your gift",
              "fields" => ["Campaign", "Amount", "Donor name", "Email"] },
            { "key" => "tribute", "kind" => "add", "object" => "Tribute", "parent" => "gift", "label" => "Honour someone",
              "fields" => ["Honoree name"] }
          ]
        end
      end
      let(:entities) do
        input = charity_entities(domain: domain.name)
        input["entities"] << { "ref" => "tribute", "name" => "Tribute", "attributes" => [
          { "name" => "Honoree name", "html_type" => "text", "rules" => [{ "type" => "presence" }] },
          { "name" => "Donation", "html_type" => "select", "rules" => [{ "type" => "presence" }],
            "options" => { "source" => "entity_entries", "entity_ref" => "donation", "label_field" => "donor_name" } }
        ] }
        ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
        outcome = Operations::Activities::Execute.call(operation: "create_entity", context: ctx, input: input)
        raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

        outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
      end

      it "locks the rows to the visitor's gift instead of refusing a list of gifts" do
        result = assemble("give_donation")
        tribute = page(result, "tribute")

        expect(result.errors).to eq([])
        expect(tribute).to be_launched
        expect(tribute.visible_audiences).to eq(["public"])
        expect(Journeys::LaunchChecks.new(result.journey).errors).to eq([])
      end
    end
  end

  context "with a donor-account donation journey" do
    let!(:domain) { create(:entity_domain, customer: customer, name: "Charity") }
    let(:brief) { AiAssistant::Subsystems::Brief.new(donor_brief) }
    let(:raw_flows) { donor_flows }
    let(:entities) do
      ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
      outcome = Operations::Activities::Execute.call(operation: "create_entity", context: ctx, input: donor_entities(domain: domain.name))
      raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

      outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
    end

    it "keeps the gift page public and member, locks the owner from the person step, and signs up only on the first step" do
      result = assemble("give_donation")
      details = page(result, "details")
      gift = page(result, "gift")
      owner = People::Ownership.owner_reference(Entity.find(entities.fetch("Donation").fetch("id")))

      expect(details.visible_audiences).to eq(["public"])
      expect(gift.visible_audiences).to eq(%w[member public])
      expect(gift).to be_launched
      expect(Pages::LaunchChecks.new(gift).audience_errors).to eq([])
      expect(gift.page_inputs).to eq([{ "field" => owner.slug, "entity_id" => entities.fetch("Donor").fetch("id").to_s }])
      expect(gift.input_fields.map { |field| field["property_slug"] }).not_to include(owner.slug)
      expect(steps(result).fetch("gift").inputs).to eq(owner.slug => "details")
      expect(details.flowchart).to eq(Flowcharts::SignUpPageFlowchart.for_customer(customer))
      expect(gift.flowchart).to eq(Flowcharts::DefaultPageFlowchart.for_customer(customer))
      expect(gift.flowchart).not_to eq(Flowcharts::SignUpPageFlowchart.for_customer(customer))
      expect(steps(result).fetch("finish").target).to eq("kind" => "record", "step" => "gift")
      expect(result.journey.visible_audiences).to eq(["public"])
      expect(Journeys::LaunchChecks.new(result.journey).errors).to eq([])
    end

    context "when the sign-up journey has three steps" do
      let(:raw_flows) do
        donor_flows.deep_dup.tap do |raw|
          raw["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"] << {
            "key" => "thanks", "kind" => "create", "object" => "Donation", "label" => "Another gift",
            "fields" => ["Amount"]
          }
        end
      end

      it "keeps later pages public only" do
        result = assemble("give_donation")

        expect(page(result, "details").visible_audiences).to eq(["public"])
        expect(page(result, "gift").visible_audiences).to eq(["public"])
        expect(page(result, "thanks").visible_audiences).to eq(["public"])
      end
    end
  end
end
