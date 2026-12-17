# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::Flows do
  let(:brief) { AiAssistant::Subsystems::Brief.new(venue_brief) }

  def check(raw, with_brief: brief, existing: {})
    AiAssistant::Subsystems::FlowCheck.call(flows: AiAssistant::Subsystems::Flows.new(raw), brief: with_brief, existing: existing)
  end

  def walk(node, path, &block)
    return unless node.is_a?(Hash)

    yield node, path
    node.fetch("properties", {}).each { |key, child| walk(child, "#{path}/#{key}", &block) }
    node.fetch("$defs", {}).each { |key, child| walk(child, "#{path}/$defs/#{key}", &block) }
    walk(node["items"], "#{path}/items", &block)
  end

  describe "the schema" do
    it "documents every position and enum value, and closes every object" do
      problems = []
      walk(described_class.schema, "#") do |node, path|
        problems << "#{path} has no description" if node["description"].blank?
        problems << "#{path} is open" if node["type"] == "object" && node["additionalProperties"] != false
        Array(node["enum"]).each { |value| problems << "#{path} #{value} undescribed" unless node.dig("x-enum-descriptions", value) }
      end

      expect(problems).to eq([])
    end

    it "accepts its own example, which passes every flow check" do
      example = described_class.schema["examples"].first
      people = [{ "name" => "Member", "audience" => "member", "sign_in" => "self_signup" }]

      expect(described_class.schema_errors(example)).to eq([])
      expect(check(example, with_brief: AiAssistant::Subsystems::Brief.new(venue_brief("people" => people)))).to eq([])
    end

    it "reports schema errors by pointer" do
      expect(described_class.schema_errors({ "objects" => [] })).to include(a_string_starting_with("/objects:"), a_string_starting_with("/:"))
    end
  end

  describe AiAssistant::Subsystems::FlowCheck do
    it "passes the venue flows" do
      expect(check(venue_flows)).to eq([])
    end

    it "catches unknown objects and states, misplaced steps and wrong sources" do
      flows = venue_flows.deep_dup
      record, review = flows["journeys"]
      record["steps"].first["kind"] = "update"
      record["steps"].second.merge!("parent" => "nowhere", "object" => "Ticket")
      review["start"]["status_in"] = ["Pending"]
      review["steps"].first.merge!("status_choices" => %w[Approved Closed], "optional" => true)

      expect(check(flows)).to include(
        "Journey record_booking step booking: a journey without a start record begins with a create step.",
        "Journey record_booking step booking: update steps need edits.",
        "Journey record_booking step guests: object Ticket is not in objects.",
        "Journey review_booking: Pending is not a state of Booking.",
        "Journey review_booking step review: the first step can't be optional.",
        "Journey review_booking step review: Closed is not a state of Booking."
      )
    end

    it "requires picked states to come with the status field, and the other way round" do
      flows = venue_flows.deep_dup
      flows["journeys"].second["steps"].first["fields"] = ["Notes"]

      expect(check(flows)).to eq(["Journey review_booking step review: status_choices need the status field in fields."])
    end

    it "ends a journey at a step that takes a payment" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["steps"].first["paid_status"] = "Approved"

      expect(check(flows)).to eq(["Journey record_booking step booking: a step that takes a payment ends its journey."])
    end

    it "keeps member journeys to people who sign in, and only public sign-up journeys continuing on" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["audience"] = "member"
      flows["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public", "continues_to" => "review_booking",
                             "steps" => [{ "key" => "me", "kind" => "create", "object" => "Venue", "label" => "Me", "fields" => ["Name"] }] }

      problems = check(flows)
      expect(problems).to include(
        "Journey record_booking: member journeys need people who sign in; the brief says they never do.",
        "Journey record_booking: member journeys need a person object.",
        "Journey join: only public sign-up journeys continue to another journey."
      )
      expect(problems).not_to include(
        "Journey join: public journeys only sign people up, so the brief must allow sign-up.",
        "Journey join: a public journey's first step creates the person object.",
        "Journey join: continues_to review_booking is not a member journey."
      )
    end

    it "rejects duplicate keys and reserved step keys" do
      flows = venue_flows.deep_dup
      flows["journeys"] << flows["journeys"].first.deep_dup
      flows["journeys"].second["steps"].first["key"] = "finish"

      expect(check(flows)).to include("Journey key record_booking is used twice.", "Journey review_booking step finish: finish is a reserved key.")
    end

    it "lets an earlier step of a signed-in journey decide whether a later one is left out" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["steps"].second["skip"] = { "by" => "booking", "when" => "the booking has no guests" }
      expect(check(flows)).to eq([])

      flows["journeys"].first["steps"].second["skip"]["by"] = "guests"
      flows["journeys"].first["steps"].first["skip"] = { "by" => "booking", "when" => "always" }
      expect(check(flows)).to include("Journey record_booking step booking: the first step can't be skipped.",
                                      "Journey record_booking step guests: skip by guests is not an earlier step.")
    end

    it "keeps public sign-up steps from deciding which steps are left out" do
      flows = venue_flows.deep_dup
      flows["objects"] << { "name" => "Member", "purpose" => "A person who signs up.", "person" => true }
      flows["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public",
                             "steps" => [
                               { "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details", "fields" => ["Phone"] },
                               { "key" => "venue", "kind" => "create", "object" => "Venue", "label" => "Your venue", "fields" => ["Name"],
                                 "skip" => { "by" => "me", "when" => "they already have a venue" } }
                             ] }
      people = [{ "name" => "Bookings staff", "audience" => "admin", "description" => "Record bookings." },
                { "name" => "Member", "audience" => "member", "sign_in" => "self_signup", "description" => "Signs up." }]

      expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(venue_brief("people" => people))))
        .to include("Journey join step venue: a public sign-up step can't decide which steps are skipped.")
    end

    it "lets a guest journey decide which later steps are left out" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["audience"] = "public"
      flows["journeys"].first["steps"].second["skip"] = { "by" => "booking", "when" => "the booking has no guests" }

      expect(check(flows)).to eq([])
    end

    it "accepts a charity where visitors give to a campaign without an account" do
      expect(check(charity_flows, with_brief: AiAssistant::Subsystems::Brief.new(charity_brief))).to eq([])
      expect(AiAssistant::Subsystems::Flows.schema_errors(charity_flows)).to eq([])
    end

    it "accepts a donor-account donation: person step then a paying gift that picks a staff catalog" do
      expect(check(donor_flows, with_brief: AiAssistant::Subsystems::Brief.new(donor_brief))).to eq([])
      expect(AiAssistant::Subsystems::Flows.schema_errors(donor_flows)).to eq([])
    end

    it "asks the brief to allow sign-up when a public journey creates the person" do
      flows = venue_flows.deep_dup
      flows["objects"] << { "name" => "Member", "purpose" => "A club member.", "person" => true }
      flows["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public",
                             "steps" => [{ "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details",
                                           "fields" => ["Phone"] }] }

      expect(check(flows)).to include(
        "Journey join: a public journey whose first step creates the person signs them up, so the brief must allow sign-up."
      )
    end

    it "keeps the person step of a public sign-up journey from taking a payment" do
      flows = venue_flows.deep_dup
      flows["objects"] << { "name" => "Member", "purpose" => "A club member.", "person" => true,
                            "status" => { "field" => "Member status", "states" => %w[Open Paid], "initial" => "Open" } }
      flows["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public",
                             "steps" => [{ "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details",
                                           "fields" => ["Phone"], "paid_status" => "Paid" }] }
      people = [{ "name" => "Member", "audience" => "member", "sign_in" => "self_signup" }]

      expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(venue_brief("people" => people))))
        .to include("Journey join step me: the person step of a public sign-up journey can't take a payment.")
    end

    context "donor-account sign-up journeys" do
      let(:brief) { AiAssistant::Subsystems::Brief.new(donor_brief) }

      it "refuses an add step after the person step" do
        flows = donor_flows.deep_dup
        gift = flows["journeys"].find { |journey| journey["key"] == "give_donation" }
        gift["steps"].last.delete("paid_status")
        gift["steps"].last.delete("processing")
        flows["objects"] << { "name" => "Tribute", "purpose" => "Someone a gift honours." }
        gift["steps"] << { "key" => "tribute", "kind" => "add", "object" => "Tribute", "parent" => "gift",
                           "label" => "Honour someone", "fields" => ["Honoree name"] }

        expect(check(flows, with_brief: brief)).to include(
          "Journey give_donation step tribute: later steps of a public sign-up journey may only create " \
          "records that belong to the person; they can't add rows, because rows under an owned record can't be public."
        )
      end

      it "refuses a paying sign-up journey that continues to another journey" do
        flows = donor_flows.deep_dup
        flows["journeys"] << { "key" => "see_gifts", "name" => "See gifts", "audience" => "member",
                               "steps" => [{ "key" => "gifts", "kind" => "create", "object" => "Donation",
                                             "label" => "Gift details", "fields" => ["Amount"] }] }
        flows["journeys"].find { |journey| journey["key"] == "give_donation" }["continues_to"] = "see_gifts"

        expect(check(flows, with_brief: brief)).to include(
          "Journey give_donation: a journey that takes a payment ends there, so it can't continue to another journey."
        )
      end

      it "refuses a non-catalog pick on a sign-up journey" do
        flows = donor_flows.deep_dup
        flows["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge." }
        flows["journeys"] << { "key" => "make_pledge", "name" => "Make a pledge", "audience" => "member",
                               "steps" => [{ "key" => "pledge", "kind" => "create", "object" => "Pledge",
                                             "label" => "Pledge details", "fields" => ["Notes"] }] }
        flows["journeys"].find { |journey| journey["key"] == "give_donation" }["steps"].last["fields"] << "Pledge"

        expect(check(flows, with_brief: brief)).to include(
          "Journey give_donation step gift: visitors would see every Pledge record in the Pledge list; " \
          "a public step picks only records staff keep, such as a catalog."
        )
      end

      it "refuses saving a reused record type that doesn't belong to a person after the person step" do
        flows = donor_flows.deep_dup
        flows["objects"].find { |object| object["name"] == "Donation" }["entity_id"] = 12

        expect(check(flows, with_brief: brief, existing: { 12 => { kind: :open, visitor_written: false } })).to include(
          "Journey give_donation step gift: existing Donation records don't belong to a person, so a public sign-up " \
          "journey can't save them after the person step; give these records their own object."
        )
        expect(check(flows, with_brief: brief, existing: { 12 => { kind: :owned, visitor_written: false } })).to eq([])
      end
    end

    it "keeps an add step from taking a payment in any audience" do
      flows = venue_flows.deep_dup
      flows["objects"].third["status"] = { "field" => "Guest status", "states" => %w[Listed Paid], "initial" => "Listed" }
      flows["journeys"].first["steps"].second["paid_status"] = "Paid"

      expect(check(flows)).to include(
        "Journey record_booking step guests: an add step can't take a payment: people may add another row, so it never ends the journey."
      )
    end

    context "guest public journeys" do
      let(:signed_in) do
        AiAssistant::Subsystems::Brief.new(venue_brief("people" => [
          { "name" => "Staff", "audience" => "admin", "description" => "Staff." },
          { "name" => "Member", "audience" => "member", "sign_in" => "self_signup", "description" => "Signs in." }
        ]))
      end

      def guest_flows
        charity_flows.deep_dup.tap do |raw|
          raw["objects"] << { "name" => "Member", "purpose" => "A person who signs in.", "person" => true }
          raw["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge." }
          raw["objects"] << { "name" => "Pledge line", "purpose" => "One row on a pledge." }
          raw["journeys"] << { "key" => "make_pledge", "name" => "Make a pledge", "audience" => "member",
                               "steps" => [
                                 { "key" => "pledge", "kind" => "create", "object" => "Pledge", "label" => "Pledge details",
                                   "fields" => ["Notes"] },
                                 { "key" => "lines", "kind" => "add", "object" => "Pledge line", "label" => "Pledge items",
                                   "parent" => "pledge", "fields" => ["Quantity"] }
                               ] }
        end
      end

      def give(raw = guest_flows)
        raw["journeys"].find { |journey| journey["key"] == "give_donation" }
      end

      it "refuses an update step" do
        flows = guest_flows
        give(flows).tap do |journey|
          journey["steps"].first.delete("paid_status")
          journey["steps"] << { "key" => "change", "kind" => "update", "object" => "Donation", "label" => "Change the gift",
                                "edits" => "gift", "fields" => ["Message"] }
        end

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey give_donation step change: visitors have no record of their own to change, so a public journey only creates records and adds rows."
        )
      end

      it "refuses a step on the person object" do
        flows = guest_flows
        give(flows).tap do |journey|
          journey["steps"].first.delete("paid_status")
          journey["steps"] << { "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details",
                                "fields" => ["Phone"] }
        end

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey give_donation step me: visitors never sign in, so a public journey doesn't save the person; " \
          "put the visitor's name and contact details on the record they submit."
        )
      end

      it "refuses picking a person, a member-owned record, or one visitors create" do
        flows = guest_flows
        flows["objects"] << { "name" => "Thanks", "purpose" => "A note that names other records." }
        flows["journeys"] << { "key" => "leave_thanks", "name" => "Leave thanks", "audience" => "public",
                               "steps" => [{ "key" => "thanks", "kind" => "create", "object" => "Thanks", "label" => "Your thanks",
                                             "fields" => %w[Member Pledge Donation] }] }

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey leave_thanks step thanks: visitors would see every Member record in the Member list; a public step picks only records staff keep, such as a catalog.",
          "Journey leave_thanks step thanks: visitors would see every Pledge record in the Pledge list; a public step picks only records staff keep, such as a catalog.",
          "Journey leave_thanks step thanks: visitors would see every Donation record in the Donation list; a public step picks only records staff keep, such as a catalog."
        )
      end

      it "refuses saving an object members also create" do
        flows = guest_flows
        flows["journeys"] << { "key" => "public_pledge", "name" => "Pledge in public", "audience" => "public",
                               "steps" => [{ "key" => "pledge", "kind" => "create", "object" => "Pledge", "label" => "Pledge details",
                                             "fields" => ["Notes"] }] }

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey public_pledge step pledge: members own Pledge records, so visitors can't save them on a public form; give visitors' records their own object."
        )
      end

      it "refuses rows nested under a record members own" do
        flows = guest_flows
        give(flows).tap do |journey|
          journey["steps"].first.delete("paid_status")
          journey["steps"] << { "key" => "lines", "kind" => "add", "object" => "Pledge line", "label" => "Pledge items",
                                "parent" => "gift", "fields" => ["Quantity"] }
        end

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey give_donation step lines: members own Pledge line records, so visitors can't save them on a public form; give visitors' records their own object."
        )
      end

      it "refuses continuing to another journey" do
        flows = guest_flows
        give(flows)["continues_to"] = "make_pledge"

        expect(check(flows, with_brief: signed_in)).to include(
          "Journey give_donation: only public sign-up journeys continue to another journey."
        )
      end

      it "refuses picking a reused entity that has a launched public page" do
        flows = charity_flows.deep_dup
        flows["objects"] << { "name" => "Gift", "purpose" => "An earlier visitor gift.", "entity_id" => 8 }
        give(flows)["steps"].first["fields"] << "Gift"

        expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(charity_brief),
                            existing: { 8 => { kind: :open, visitor_written: true } })).to include(
          "Journey give_donation step gift: visitors would see every Gift record in the Gift list; a public step picks only records staff keep, such as a catalog."
        )
      end

      it "refuses picking a reused owned entity" do
        flows = charity_flows.deep_dup
        flows["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge.", "entity_id" => 7 }
        give(flows)["steps"].first["fields"] << "Pledge"

        expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(charity_brief),
                            existing: { 7 => { kind: :owned, visitor_written: false } })).to include(
          "Journey give_donation step gift: visitors would see every Pledge record in the Pledge list; a public step picks only records staff keep, such as a catalog."
        )
      end

      it "refuses a guest step on a reused owned entity" do
        flows = charity_flows.deep_dup
        flows["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge.", "entity_id" => 7 }
        flows["journeys"] << { "key" => "public_pledge", "name" => "Pledge in public", "audience" => "public",
                               "steps" => [{ "key" => "pledge", "kind" => "create", "object" => "Pledge", "label" => "Pledge details",
                                             "fields" => ["Notes"] }] }

        expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(charity_brief),
                            existing: { 7 => { kind: :owned, visitor_written: false } })).to include(
          "Journey public_pledge step pledge: members own Pledge records, so visitors can't save them on a public form; give visitors' records their own object."
        )
      end

      it "lets a public step pick a reused staff catalog" do
        flows = charity_flows.deep_dup
        flows["objects"].find { |object| object["name"] == "Campaign" }["entity_id"] = 9

        expect(check(flows, with_brief: AiAssistant::Subsystems::Brief.new(charity_brief),
                            existing: { 9 => { kind: :open, visitor_written: false } })).to eq([])
      end
    end

    it "refuses an update step in a public sign-up journey once" do
      flows = venue_flows.deep_dup
      flows["objects"] << { "name" => "Member", "purpose" => "A club member.", "person" => true }
      flows["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public",
                             "steps" => [
                               { "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details",
                                 "fields" => ["Phone"] },
                               { "key" => "change", "kind" => "update", "object" => "Member", "label" => "Fix details",
                                 "edits" => "me", "fields" => ["Phone"] }
                             ] }
      people = [{ "name" => "Bookings staff", "audience" => "admin", "description" => "Record bookings." },
                { "name" => "Member", "audience" => "member", "sign_in" => "self_signup", "description" => "Signs up." }]
      message = "Journey join step change: visitors have no record of their own to change, so a public journey only creates records and adds rows."

      problems = check(flows, with_brief: AiAssistant::Subsystems::Brief.new(venue_brief("people" => people)))
      expect(problems).to include(message)
      expect(problems.count(message)).to eq(1)
    end

    it "wants a step for every state after the initial one, except on an existing entity" do
      flows = venue_flows.deep_dup
      flows["journeys"].second["steps"].first["status_choices"] = ["Approved"]
      problem = "Booking: no step moves a record to Declined. Add the step that does, or leave the state out and list what sets it under not_covered."

      expect(check(flows)).to eq([problem])

      flows["objects"].second["entity_id"] = 42
      expect(check(flows)).to eq([])
    end

    it "names each journey once and labels each step by what the person does" do
      flows = venue_flows.deep_dup
      flows["journeys"].second["name"] = " record a  BOOKING "
      flows["journeys"].second["steps"].first["label"] = "booking"

      expect(check(flows)).to eq([
        "Journey name record a booking is used twice; name each journey after the task it gets done.",
        "Journey review_booking step review: the label only repeats Booking; say what the person does on this page, such as Booking details."
      ])
    end

    it "lets only a step that confirms or takes a payment go without fields" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["steps"].each { |step| step["fields"] = [] }
      review = flows["journeys"].second["steps"].first
      review.merge!("fields" => [], "status_choices" => [])

      expect(described_class.call(flows: AiAssistant::Subsystems::Flows.new(flows), brief: brief)).to include(
        "Journey record_booking step booking: create steps need at least one field people fill in.",
        "Journey record_booking step guests: add steps need at least one field people fill in.",
        "Journey review_booking step review: it has no fields and changes nothing; give it fields, a status change, a payment or processing."
      )

      review["status_to"] = "Approved"
      expect(check(flows)).not_to include(a_string_starting_with("Journey review_booking step review:"))
    end

    context "with a shop where members order shop items" do
      let(:brief) { AiAssistant::Subsystems::Brief.new(venue_brief("people" => [{ "name" => "Shopper", "audience" => "member", "sign_in" => "self_signup" }])) }
      let(:place_order) do
        { "key" => "place_order", "name" => "Place an order", "audience" => "member",
          "steps" => [
            { "key" => "order", "kind" => "create", "object" => "Order", "label" => "Delivery details", "fields" => ["Delivery address", "Notes"] },
            { "key" => "items", "kind" => "add", "object" => "Order line", "label" => "Choose items", "parent" => "order",
              "fields" => ["Shop item", "Quantity", "Notes"], "processing" => "Refuse when the quantity is more than the stock on hand." },
            { "key" => "pay", "kind" => "update", "object" => "Order", "label" => "Review and pay", "edits" => "order", "fields" => [],
              "processing" => "Take payment of the order total.", "paid_status" => "Paid" }
          ] }
      end
      let(:shop) do
        { "objects" => [
            { "name" => "Shopper", "purpose" => "A person who buys from the shop.", "person" => true },
            { "name" => "Shop item", "purpose" => "One good for sale." },
            { "name" => "Order", "purpose" => "One shopper's purchase.",
              "status" => { "field" => "Order status", "states" => %w[Open Paid], "initial" => "Open" } },
            { "name" => "Order line", "purpose" => "One shop item and quantity on an order." }
          ],
          "journeys" => [place_order] }
      end

      it "accepts one sitting that saves the order, adds its lines and confirms with payment" do
        expect(described_class.call(flows: AiAssistant::Subsystems::Flows.new(shop), brief: brief)).to eq([])
        expect(AiAssistant::Subsystems::Flows.schema_errors(shop)).to eq([])
      end

      it "refuses an order that is its own first line" do
        place_order["steps"].first["fields"] = ["Shop item", "Quantity", "Notes"]

        expect(described_class.call(flows: AiAssistant::Subsystems::Flows.new(shop), brief: brief)).to eq([
          "Journey place_order step order picks Shop item, which the Order line rows of step items pick; " \
          "the Order step captures only the Order's own fields."
        ])
      end

      it "tells the step before a confirmation that the next page only asks to confirm" do
        needs = AiAssistant::Subsystems::ProcessingBrief.needs(flows: AiAssistant::Subsystems::Flows.new(shop), brief: brief, entities: {})

        expect(needs.find { |need| need["step"] == "items" }.fetch("purpose"))
          .to include("Next page: \"Review and pay\", which changes the Order and only asks the person to confirm.")
      end
    end
  end

  describe "steps an earlier step's processing may leave out" do
    let(:flows) do
      raw = venue_flows.deep_dup
      raw["journeys"].first["steps"].first.delete("processing")
      raw["journeys"].first["steps"].first.delete("values")
      raw["journeys"].first["steps"].second["skip"] = { "by" => "booking", "when" => "the booking has no guests" }
      described_class.new(raw)
    end
    let(:journey) { flows.journeys.first }
    let(:booking_step) { flows.steps(journey).first }

    it "names the later steps a step's submit decides on, and gives that step written processing" do
      expect(flows.skipped_by(journey, booking_step).map { |row| row["key"] }).to eq(["guests"])
      expect(flows.skipped_by(journey, flows.steps(journey).second)).to eq([])
      expect(flows.processing?(booking_step, journey)).to be(true)
      expect(flows.processing?(booking_step)).to be(false)
    end

    it "accepts the skip rule and a journey description in the schema" do
      raw = venue_flows.deep_dup
      raw["journeys"].first["description"] = "Admins record a booking and its guests."
      raw["journeys"].first["steps"].second["skip"] = { "by" => "booking", "when" => "the booking has no guests" }
      expect(described_class.schema_errors(raw)).to eq([])

      raw["journeys"].first["steps"].second["skip"] = { "by" => "Booking!", "when" => "", "extra" => 1 }
      expect(described_class.schema_errors(raw)).not_to be_empty
    end

    it "tells the processing which later steps to leave out and when" do
      needs = AiAssistant::Subsystems::ProcessingBrief.needs(flows: flows, brief: brief, entities: {})
      purpose = needs.find { |need| need["step"] == "booking" }.fetch("purpose")

      expect(purpose).to include("use skip_journey_steps with the step key",
                                 "- leave out \"Guests\" (step key guests) when the booking has no guests")
      expect(needs.find { |need| need["step"] == "guests" }).to be_nil
    end
  end

  describe AiAssistant::Subsystems::ProcessingBrief do
    it "numbers needs whose names read the same within the name limit" do
      raw = venue_flows.deep_dup
      long = "A" * 90
      raw["journeys"].each { |journey| journey["name"] = long }
      raw["journeys"].second["steps"].first["processing"] = "Note who made the decision."

      needs = described_class.needs(flows: AiAssistant::Subsystems::Flows.new(raw), brief: brief, entities: {})

      expect(needs.pluck("name")).to eq([long.first(80), "#{long.first(76)} (2)"])
    end

    it "writes a public payment need for a guest journey and none for a one-step sign-up journey" do
      raw = charity_flows.deep_dup
      raw["objects"] << { "name" => "Member", "purpose" => "A person who signs up.", "person" => true }
      raw["journeys"] << { "key" => "join", "name" => "Join", "audience" => "public",
                           "steps" => [{ "key" => "me", "kind" => "create", "object" => "Member", "label" => "Your details",
                                         "fields" => ["Phone"], "processing" => "Send a welcome email." }] }
      people = [{ "name" => "Staff", "audience" => "admin" },
                { "name" => "Member", "audience" => "member", "sign_in" => "self_signup" }]
      needs = described_class.needs(flows: AiAssistant::Subsystems::Flows.new(raw),
                                    brief: AiAssistant::Subsystems::Brief.new(venue_brief("people" => people)),
                                    entities: {})
      gift = needs.find { |need| need["step"] == "gift" }

      expect(needs.map { |need| need["journey"] }).to eq(["give_donation"])
      expect(gift.fetch("audience")).to eq("public")
      expect(gift.fetch("purpose")).to include(
        "Payment: take the payment with request_payment on this record and put Donation status = Paid in its paidFields"
      )
    end

    it "writes a payment need for a sign-up journey's later gift step, never the person step" do
      needs = described_class.needs(flows: AiAssistant::Subsystems::Flows.new(donor_flows),
                                    brief: AiAssistant::Subsystems::Brief.new(donor_brief), entities: {})

      expect(needs.map { |need| [need["journey"], need["step"]] }).to eq([%w[give_donation gift]])
      expect(needs.first.fetch("purpose")).to include(
        "Payment: take the payment with request_payment on this record and put Donation status = Paid in its paidFields"
      )
    end
  end

  describe "signup, staff-kept, payment and build order" do
    let(:flows) { described_class.new(charity_flows) }

    it "treats only a public first step that creates the person as sign-up" do
      expect(flows.signup?(flows.journey("give_donation"))).to be(false)
      expect(flows.signup?(flows.journey("add_campaign"))).to be(false)

      raw = charity_flows.deep_dup
      raw["objects"] << { "name" => "Donor", "purpose" => "A person who gives.", "person" => true }
      with_person = described_class.new(raw)
      expect(with_person.signup?(with_person.journey("give_donation"))).to be(false)

      raw["journeys"].unshift({ "key" => "join", "name" => "Join", "audience" => "public",
                                "steps" => [{ "key" => "me", "kind" => "create", "object" => "Donor", "label" => "Your details",
                                              "fields" => ["Email"] }] })
      signed = described_class.new(raw)
      expect(signed.signup?(signed.journey("join"))).to be(true)
      expect(signed.signup?(signed.journey("give_donation"))).to be(false)
    end

    it "treats only staff catalog records as ones a public step may pick" do
      expect(flows.staff_kept?(flows.object("Campaign"))).to be(true)
      expect(flows.staff_kept?(flows.object("Donation"))).to be(false)

      raw = charity_flows.deep_dup
      raw["objects"] << { "name" => "Donor", "purpose" => "A person who gives.", "person" => true }
      raw["objects"] << { "name" => "Pledge", "purpose" => "A member's pledge." }
      raw["journeys"] << { "key" => "make_pledge", "name" => "Make a pledge", "audience" => "member",
                           "steps" => [{ "key" => "pledge", "kind" => "create", "object" => "Pledge", "label" => "Pledge details",
                                         "fields" => ["Notes"] }] }
      owned = described_class.new(raw)

      expect(owned.staff_kept?(owned.object("Donor"))).to be(false)
      expect(owned.staff_kept?(owned.object("Pledge"))).to be(false)
      expect(owned.staff_kept?(owned.object("Campaign"))).to be(true)
    end

    it "treats objects a later sign-up create step saves as belonging to the person" do
      donor = described_class.new(donor_flows)

      expect(donor.member_owned?(donor.object("Donation"))).to be(true)
      expect(donor.member_owned?(donor.object("Donor"))).to be(false)
      expect(donor.member_owned?(donor.object("Campaign"))).to be(false)
      expect(donor.staff_kept?(donor.object("Campaign"))).to be(true)
    end

    it "knows which journeys take a payment" do
      expect(flows.pays?(flows.journey("give_donation"))).to be(true)
      expect(flows.pays?(flows.journey("add_campaign"))).to be(false)
    end

    it "builds only sign-up journeys last, and leaves guest journeys in place" do
      raw = charity_flows.deep_dup
      raw["objects"] << { "name" => "Donor", "purpose" => "A person who gives.", "person" => true }
      raw["journeys"].unshift({ "key" => "join", "name" => "Join", "audience" => "public",
                                "steps" => [{ "key" => "me", "kind" => "create", "object" => "Donor", "label" => "Your details",
                                              "fields" => ["Email"] }] })
      ordered = described_class.new(raw)

      expect(raw["journeys"].map { |journey| journey["key"] }).to eq(%w[join add_campaign give_donation])
      expect(ordered.build_order.map { |journey| journey["key"] }).to eq(%w[add_campaign give_donation join])
    end
  end

  describe AiAssistant::Subsystems::Lifecycles do
    it "lets whoever walks a journey make its status moves, and a payment move it on its own" do
      flows = venue_flows.deep_dup
      flows["objects"].second["status"]["states"] << "Paid"
      flows["journeys"] << { "key" => "pay", "name" => "Pay", "audience" => "admin", "start" => { "object" => "Booking", "status_in" => ["Approved"] },
                             "steps" => [{ "key" => "pay", "kind" => "update", "object" => "Booking", "label" => "Pay", "edits" => "start",
                                           "fields" => ["Booking date"], "status_to" => "Approved", "paid_status" => "paid" }] }

      expect(described_class.call(AiAssistant::Subsystems::Flows.new(flows))).to eq(
        "booking" => [
          { "from" => "Requested", "to" => "Approved", "by" => ["admin"] },
          { "from" => "Requested", "to" => "Declined", "by" => ["admin"] },
          { "from" => "Approved", "to" => "Paid", "by" => ["system"] }
        ]
      )
    end

    it "moves a new record from its initial state when the create step sets one" do
      flows = venue_flows.deep_dup
      flows["journeys"].first["steps"].first["status_to"] = "Approved"

      expect(described_class.call(AiAssistant::Subsystems::Flows.new(flows))["booking"]).to include({ "from" => "Requested", "to" => "Approved", "by" => ["admin"] })
    end
  end

  describe AiAssistant::Subsystems::Coverage do
    let(:customer) { create(:customer) }
    let(:flows) { AiAssistant::Subsystems::Flows.new(venue_flows) }
    let(:needs) { AiAssistant::Subsystems::EntityNeeds.call(flows: flows, brief: brief) }
    let(:mapper) { EntityDefinitions::Api::Mapper.new(customer: customer) }

    def definitions(input = venue_entities)
      input["entities"].to_h { |spec| [spec["name"].downcase, mapper.to_definition(spec)] }
    end

    def handles = needs.to_h { |need| [need.key, { "entity_ref" => need.ref }] }

    def coverage(input = venue_entities)
      described_class.call(needs: needs, definitions: definitions(input), customer_id: customer.id, logins: false, handles: handles)
    end

    it "accepts entities that give the flows every field, reference and status move" do
      expect(coverage).to eq([])
    end

    it "names what is missing" do
      input = venue_entities.deep_dup
      booking = input["entities"].second
      booking["attributes"].delete_at(1)
      booking["attributes"].last["lifecycle"]["transitions"].pop
      input["entities"].third["attributes"].pop
      input["entities"].shift

      expect(coverage(input)).to eq([
        "Entity Venue is missing; create it with ref \"venue\".",
        "Booking: add the field Booking date.",
        "Booking: let admin move Booking status from Requested to Declined in its lifecycle.",
        "Guest: add a reference to Booking."
      ])
    end

    it "matches a reference to an existing entity by its id, never by its name" do
      input = venue_entities.deep_dup
      guest_booking = input["entities"].third["attributes"].last
      guest_booking["options"] = { "source" => "entity_entries", "entity_id" => 42, "label_field" => "booking_date" }
      by_id = handles.merge("booking" => { "entity_id" => 42 })
      other_id = handles.merge("booking" => { "entity_id" => 43 })

      run = ->(with) { described_class.call(needs: needs, definitions: definitions(input), customer_id: customer.id, logins: false, handles: with) }

      expect(run.call(by_id)).to eq([])
      expect(run.call(other_id)).to eq(["Guest: add a reference to Booking."])
    end

    it "wants the status as a select with its states and the initial state as default" do
      input = venue_entities.deep_dup
      status = input["entities"].second["attributes"].last
      status["options"]["values"] = [{ "label" => "Requested" }, { "label" => "Approved", "default" => true }, { "label" => "Declined" }]

      expect(coverage(input)).to eq(["Booking: make Requested the default option of Booking status."])

      status["options"]["values"].pop
      expect(coverage(input)).to eq(["Booking: give Booking status the options Declined."])
    end

    it "wants a field naming another object to reference it" do
      input = venue_entities.deep_dup
      input["entities"].second["attributes"][0] = { "name" => "Venue", "html_type" => "text" }

      expect(needs.find { |need| need.name == "Booking" }.references).to eq(["Venue"])
      expect(coverage(input)).to eq(["Booking: make Venue a reference to Venue (html_type select, options source entity_entries)."])
    end

    it "wants only the default option on a status no step changes" do
      flows = venue_flows.tap { |raw| raw["journeys"].pop }
      needs = AiAssistant::Subsystems::EntityNeeds.call(flows: AiAssistant::Subsystems::Flows.new(flows), brief: brief)
      input = venue_entities.deep_dup
      input["entities"].second["attributes"].last.delete("lifecycle")
      run = -> { described_class.call(needs: needs, definitions: definitions(input), customer_id: customer.id, logins: false, handles: handles) }

      expect(run.call).to eq([])

      input["entities"].second["attributes"].last["options"]["values"].first.delete("default")
      expect(run.call).to eq(["Booking: make Requested the only default option of Booking status."])
    end
  end

  describe AiAssistant::Subsystems::EntityNeeds do
    it "gives a donation created after the person step an owner reference to that person" do
      needs = described_class.call(flows: AiAssistant::Subsystems::Flows.new(donor_flows),
                                   brief: AiAssistant::Subsystems::Brief.new(donor_brief))
      donation = needs.find { |need| need.name == "Donation" }
      described = described_class.describe(
        needs, person_model: EntityDefinitions::Capabilities::PERSON_MODEL, logins: true,
               handles: needs.to_h { |need| [need.key, { "entity_ref" => need.ref }] }, person: "Donor"
      )

      expect(donation.owned).to be(true)
      expect(described).to include("Each record belongs to one Donor: add an owner reference to Donor")
    end
  end
end
