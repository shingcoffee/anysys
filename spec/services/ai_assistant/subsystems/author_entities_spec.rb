# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AuthorEntities do
  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:build) do
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                        blueprint: { "domain" => "Venue Bookings", "brief" => venue_brief })
  end

  def chat(*replies)
    lambda do |*|
      reply = replies.shift
      reply.is_a?(Hash) && reply.key?(:outcome) ? reply : { outcome: :success, text: reply, raw: {} }
    end
  end

  it "puts the last repair problems on the result when the replies stay unusable" do
    result = described_class.call(build: build, flows: AiAssistant::Subsystems::Flows.new(venue_flows),
                                  chat: chat(*(["not json"] * described_class::ATTEMPTS)))

    expect(result).to have_attributes(ok: false, problems: [AiAssistant::Subsystems::RepairLoop::NOT_JSON],
                                      errors: [I18n.t("ai_assistant.subsystems.build.entities_failed")])
  end

  it "sends a compact schema and the stage's own guide, not the chat assistant's" do
    prompts = []
    chat = lambda do |messages, **|
      prompts << messages.first[:content]
      { outcome: :success, text: "not json", raw: {} }
    end
    described_class.call(build: build, flows: AiAssistant::Subsystems::Flows.new(venue_flows), chat: chat)

    expect(prompts.first).to include('{"title":', "## label_field", "## Before you reply, check", "<example_reply>")
    expect(prompts.first).not_to include("{schema}", "Choose the tool", "Updates are typed change ops")
  end

  # The prompt's one-shot example: the user message the stage writes for these
  # flows, and a reply that passes every check on the first attempt.
  describe "the prompt's example" do
    let(:person_model) { EntityDefinitions::Capabilities::PERSON_MODEL }
    let(:document) { AiAssistant::Assistant::Prompt::Document.read("subsystem_entities") }
    let(:example) { JSON.parse(document[%r{<example_reply>(.*)</example_reply>}m, 1]) }
    let(:needs) { AiAssistant::Subsystems::EntityNeeds.call(flows: AiAssistant::Subsystems::Flows.new(grooming_flows), brief: nil) }
    let(:handles) { needs.to_h { |need| [need.key, { "entity_ref" => need.ref }] } }

    before { enable_module!("authentication", customer, name: "Authentication").set_extendable_model!(person_model, true) }

    def update(key, audience, from, to)
      { "key" => key, "name" => key.humanize, "audience" => audience, "start" => { "object" => "Appointment", "status_in" => from },
        "steps" => [{ "key" => key, "kind" => "update", "object" => "Appointment", "label" => key.humanize, "edits" => "start",
                      "fields" => [], "status_to" => to }] }
    end

    def grooming_flows
      {
        "objects" => [
          { "name" => "Client", "purpose" => "A dog owner who signs in to book grooming appointments.", "person" => true },
          { "name" => "Service", "purpose" => "A grooming service the salon offers, with its price." },
          { "name" => "Appointment", "purpose" => "One grooming slot a client books for a service.",
            "status" => { "field" => "Appointment status", "states" => %w[Requested Confirmed Cancelled], "initial" => "Requested" } }
        ],
        "journeys" => [
          { "key" => "join", "name" => "Join", "audience" => "public", "continues_to" => "book",
            "steps" => [{ "key" => "details", "kind" => "create", "object" => "Client", "label" => "Your details",
                          "fields" => ["Name", "Email", "Phone", "Dog's name"] }] },
          { "key" => "add_service", "name" => "Add a service", "audience" => "admin",
            "steps" => [{ "key" => "service", "kind" => "create", "object" => "Service", "label" => "Service", "fields" => %w[Name Price] }] },
          { "key" => "book", "name" => "Book", "audience" => "member",
            "steps" => [{ "key" => "booking", "kind" => "create", "object" => "Appointment", "label" => "Booking",
                          "fields" => %w[Service Date], "system_fields" => ["Price"], "processing" => "Set Price to the service's price." }] },
          update("confirm", "admin", ["Requested"], "Confirmed"),
          update("cancel", "member", ["Requested"], "Cancelled"),
          update("staff_cancel", "admin", %w[Requested Confirmed], "Cancelled")
        ]
      }
    end

    it "shows the entities exactly as the stage describes them" do
      described = AiAssistant::Subsystems::EntityNeeds.describe(
        needs, person_model: person_model, logins: true, handles: handles, person: "Client",
               inherited: AiAssistant::Subsystems::Coverage.inherited_slugs(customer.id, person_model)
      )

      expect(document).to include(described)
    end

    it "is a reply create_entity accepts and the flows' coverage passes" do
      create(:entity_domain, customer: customer, name: example["domain"])
      mapper = EntityDefinitions::Api::Mapper.new(customer: customer)
      definitions = example["entities"].to_h { |spec| [spec["name"].downcase, mapper.to_definition(spec)] }
      context = Operations::Context.new(customer: customer, actor: user, channel: "assistant", conversation: conversation)

      outcome = Operations::Activities::Execute.call(operation: "create_entity", input: example, context: context)

      expect(outcome.violations).to eq([])
      expect(AiAssistant::Subsystems::Coverage.call(needs: needs, definitions: definitions, customer_id: customer.id,
                                                    logins: true, handles: handles)).to eq([])
    end
  end
end
