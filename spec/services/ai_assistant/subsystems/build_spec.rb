# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::Build do
  let(:customer) { create(:customer) }
  let(:owner) { find_or_create_platform_owner }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:user) { admin }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:flowchart_word) { /flowchart|流程图/i }
  let(:paid) { true }

  before do
    create(:billing_subscription, customer: customer) if paid
    enable_ai_assistant!(customer)
    allow(AiAssistant::Stream).to receive(:broadcast_message)
    allow(AiAssistant::Stream).to receive(:broadcast_message_replace)
    say("Build venue bookings. Email the team at bookings@club.test.")
  end

  def say(body)
    create(:ai_assistant_message, conversation: conversation, customer: customer, role: "user", body: body)
  end

  def start(brief = venue_brief)
    ctx = Operations::Context.new(customer: customer, actor: user, channel: "assistant", conversation: conversation)
    outcome = Operations::Activities::Execute.call(operation: "start_subsystem_build", context: ctx, input: brief)
    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    AiAssistant::SubsystemBuild.find(outcome.data["build"])
  end

  def step(id, action, config)
    { "id" => id, "type" => "process", "label" => action, "steps" => [{ "action" => action, "config" => config }] }
  end

  def apply(*extras)
    processes = [step("p1", "build_contract", { "contractClass" => "EntityEntryContract", "modelVariable" => "model" }),
                 step("p2", "validate_contract", {}), step("p3", "save_model", {})]
    extras.each_with_index { |extra, index| processes << step("p#{index + 4}", extra["action"], extra["config"]) }
    ids = ["start_1", *processes.map { |process| process["id"] }, "end_1"]
    { intent: "apply_flowchart", reply: "Writing it.", updates_confirmed: false,
      flowchart: { "name" => "Model chose this name",
                   "elements" => [{ "id" => "start_1", "type" => "start", "label" => "Start" }, *processes,
                                  { "id" => "end_1", "type" => "end", "label" => "End" }],
                   "connections" => ids.each_cons(2).map { |from, to| { "from" => from, "to" => to } } } }.to_json
  end

  def log_step = { "action" => "log", "config" => { "messageTemplate" => "New booking", "includeBacktrace" => false, "structured" => false } }

  def run(build, *replies)
    calls = []
    chat = lambda do |messages, **|
      calls << messages
      reply = replies.shift
      reply.is_a?(Hash) && reply.key?(:outcome) ? reply : { outcome: :success, text: reply, raw: {} }
    end
    described_class.call(build: build.reload, chat: chat)
    calls
  end

  def flows_json(flows = venue_flows) = flows.to_json

  def flows_matching(**ids)
    venue_flows.tap do |flows|
      ids.each { |name, id| flows["objects"].find { |object| object["name"] == name.to_s }["entity_id"] = id }
    end
  end
  def entities_json(input = venue_entities) = input.to_json

  def in_domain(entity, name = "Venue Bookings")
    domain = EntityDomain.find_by_name(customer.id, name) || create(:entity_domain, customer: customer, name: name)
    EntityDomains::Memberships.place!(entity, domain)
    entity
  end
  def processing_name = "Record a booking: Booking details"
  def journey(key) = Journey.for_customer(customer.id).find_by!(key: key)
  def entity(name) = Entity.find_by!(customer_id: customer.id, name: name)
  def build_messages = conversation.messages.where(role: "assistant").order(:id)
  def page(id) = Page.find(id)

  it "designs the flows, then the entities, builds every step's page, writes and binds processing, launches and reports" do
    build = start

    calls = run(build, flows_json, entities_json, apply(log_step))

    expect(build.reload).to have_attributes(status: "finished", stage: "report")
    domain = EntityDomain.find_by_name(customer.id, "Venue Bookings")
    expect(%w[Venue Booking Guest].map { |name| EntityDomains::Memberships.domain_id_for(customer.id, entity(name).id) }).to all(eq(domain.id))

    flows_call, entities_call, processing_call = calls
    expect(flows_call.first[:content]).to include("You design the business flows", '"title": "Business flows"')
    expect(flows_call.last[:content]).to include('"Staff book a venue"')
    expect(entities_call.last[:content]).to include("### Booking", "lifecycle transitions: Requested -> Approved by admin; Requested -> Declined by admin",
                                                    "Its rows belong to a Booking")
    expect(processing_call.last[:content]).to include(%(named "#{processing_name}"), "Email the bookings team the venue and date.",
                                                      %(Next page: "Guests"), "- Bookings team email: bookings@club.test")

    recorded = journey("record_booking")
    expect(recorded).to be_launched
    steps = recorded.steps_definition.steps
    expect(steps.map { |row| [row.key, row.kind] }).to eq([%w[booking create], %w[guests relate], %w[finish finish]])
    expect(steps.second).to have_attributes(inputs: { "booking" => "booking" }, repeat: true, optional: true)
    pages = build.results.dig("journeys", "record_booking", "pages")
    booking_page = page(pages["booking"])
    expect(booking_page).to have_attributes(name: "Record a booking: Booking details", entity_id: entity("Booking").id)
    expect(booking_page.input_fields.map { |field| field["property_slug"] }).to eq(%w[venue booking_date])
    expect(booking_page.flowchart.name).to eq(processing_name)
    expect(page(pages["guests"]).page_inputs).to eq([{ "field" => "booking", "entity_id" => entity("Booking").id.to_s }])
    expect(page(pages["guests"]).success_message).to eq("Booking recorded.")

    reviewed = journey("review_booking")
    expect(reviewed).to be_launched
    record, review = reviewed.steps_definition.steps
    expect(record).to have_attributes(kind: "record", entity_id: entity("Booking").id.to_s, when: { "field" => "booking_status", "in" => ["Requested"] })
    expect(review).to have_attributes(kind: "update", record: "record")
    review_page = page(build.results.dig("journeys", "review_booking", "pages", "review"))
    expect(review_page.configuration_json.dig("form_settings", "modes")).to eq(%w[update])
    expect(Entities::Lifecycle.next_states(entity("Booking"), "booking_status", "Requested", audience: "admin")).to eq(%w[Approved Declined])

    report = build_messages.last.body
    expect(report).to include(
      I18n.t("ai_assistant.subsystems.report.entity_created", name: "Booking"),
      I18n.t("ai_assistant.subsystems.report.journey_launched", name: "Review a booking"),
      I18n.t("ai_assistant.subsystems.report.processing_bound", name: processing_name, page: booking_page.name),
      "Reminder emails before the booking"
    )
    expect(build_messages.map(&:body).join).not_to match(flowchart_word)
    expect(build_messages.map(&:body).join).not_to match(/journey|page skeleton|\bentit/i)
  end

  describe "with page skeletons to pick from" do
    let!(:calm) { create(:page_skeleton, key: "calm_clinic", name: "Calm clinic", description: "Best for healthcare forms.") }
    let!(:bold) { create(:page_skeleton, key: "bold_blocks", name: "Bold blocks", description: "Best for launches.") }

    def skeleton_json(key) = { page_skeleton: key }.to_json
    def choosing_skeleton?(messages) = messages.first[:content].include?("You choose the page skeleton")

    # The skeleton is chosen while the flows are designed, so its replies are
    # handed out by prompt rather than by call order.
    def run(build, *replies, skeleton: [])
      calls = []
      chat = lambda do |messages, **|
        calls << messages
        reply = (choosing_skeleton?(messages) ? skeleton : replies).shift
        reply.is_a?(Hash) && reply.key?(:outcome) ? reply : { outcome: :success, text: reply, raw: {} }
      end
      described_class.call(build: build.reload, chat: chat)
      calls
    end

    it "creates the domain with the skeleton the model picks, renders its pages with it and reports it" do
      build = start

      calls = run(build, flows_json, entities_json, apply(log_step), skeleton: [skeleton_json("bold_blocks")])

      expect(build.reload.status).to eq("finished")
      expect(calls.map { |messages| messages.first[:content] }).to include(a_string_including("You choose the page skeleton"),
                                                                          a_string_including("You design the business flows"))
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to eq("bold_blocks")
      booking_page = page(build.results.dig("journeys", "record_booking", "pages", "booking"))
      expect(Current.set(customer: customer) { PageSkeletons::Resolver.call(page: booking_page) }.style.key).to eq("bold_blocks")
      expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.report.page_skeleton", name: "Bold blocks"))
    end

    it "keeps an existing domain's skeleton without asking for one" do
      create(:entity_domain, customer: customer, name: "Venue Bookings", page_skeleton_key: "calm_clinic")
      build = start

      calls = run(build, flows_json, entities_json, apply(log_step))

      expect(build.reload.status).to eq("finished")
      expect(calls.map { |messages| messages.first[:content] }.join).not_to include("You choose the page skeleton")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to eq("calm_clinic")
      expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.report.page_skeleton", name: "Calm clinic"))
    end

    it "creates the domain without a skeleton when the model never names a listed one" do
      build = start

      run(build, flows_json, entities_json, apply(log_step), skeleton: [skeleton_json("glassy"), "not json"])

      expect(build.reload.status).to eq("finished")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to be_nil
      expect(build_messages.last.body).not_to include("Calm clinic", "Bold blocks")
    end

    def choosing(build, meanwhile:)
      replies = [flows_json, entities_json]
      chat = lambda do |messages, **|
        if choosing_skeleton?(messages)
          meanwhile.call
          next { outcome: :success, text: skeleton_json("bold_blocks"), raw: {} }
        end
        { outcome: :success, text: replies.shift || apply(log_step), raw: {} }
      end
      described_class.call(build: build.reload, chat: chat)
    end

    it "designs the flows while it chooses the skeleton" do
      build = start
      designing = Concurrent::Event.new
      replies = [flows_json, entities_json]
      chat = lambda do |messages, **|
        if choosing_skeleton?(messages)
          raise "the flows were not designed meanwhile" unless designing.wait(5)

          next { outcome: :success, text: skeleton_json("bold_blocks"), raw: {} }
        end
        designing.set
        { outcome: :success, text: replies.shift || apply(log_step), raw: {} }
      end

      described_class.call(build: build.reload, chat: chat)

      expect(build.reload.status).to eq("finished")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to eq("bold_blocks")
    end

    it "creates the domain, then retries the flows later, when only the flows can't be reached" do
      build = start
      clear_enqueued_jobs

      expect { run(build, { outcome: :unreachable }, skeleton: [skeleton_json("calm_clinic")]) }
        .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id)

      expect(build.reload).to have_attributes(status: "running", stage: "journeys")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to eq("calm_clinic")
    end

    it "reuses a same-name domain created while the skeleton was being chosen" do
      build = start
      existing = nil

      choosing(build, meanwhile: -> { existing = create(:entity_domain, customer: customer, name: "Venue Bookings") })

      expect(build.reload.status).to eq("finished")
      expect(build.results["domain_id"]).to eq(existing.id)
      expect(existing.reload.page_skeleton_key).to be_nil
    end

    it "creates the domain without the skeleton when it was archived while being chosen" do
      build = start

      choosing(build, meanwhile: -> { bold.update!(archived: true) })

      expect(build.reload.status).to eq("finished")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to be_nil
    end

    it "retries the choice later, before creating the domain, when the AI service can't be reached" do
      build = start
      clear_enqueued_jobs

      expect { run(build, flows_json, skeleton: [{ outcome: :unreachable }]) }
        .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id)
      expect(build.reload).to have_attributes(status: "running", stage: "domain")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings")).to be_nil

      run(build, flows_json, entities_json, apply(log_step), skeleton: [skeleton_json("calm_clinic")])

      expect(build.reload.status).to eq("finished")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to eq("calm_clinic")
    end
  end

  describe "on a free plan" do
    let(:paid) { false }
    let(:staff_flows) { venue_flows.tap { |flows| flows["journeys"].first["steps"].first.except!("processing", "values") } }

    before { create(:page_skeleton, key: "calm_clinic", name: "Calm clinic", description: "Best for healthcare forms.") }

    def contents(calls) = calls.map { |messages| messages.first[:content] }.join

    it "designs staff journeys only, picks no skeleton, writes no processing and keeps the shared processing on every page" do
      build = start
      expect(build).to be_admin_only

      calls = run(build, flows_json(staff_flows), entities_json)

      expect(build.reload).to have_attributes(status: "finished", stage: "report")
      expect(calls.size).to eq(2)
      flows_prompt = calls.first.first[:content]
      expect(flows_prompt).to include("This workspace's plan builds back-office systems", %("enum": [\n        "admin"\n      ]))
      expect(flows_prompt).not_to include('"audience": "member"', '"public"', '"paid_status"', '"processing"')
      expect(contents(calls)).not_to include("You choose the page skeleton")
      expect(EntityDomain.find_by_name(customer.id, "Venue Bookings").page_skeleton_key).to be_nil

      page_ids = build.results["journeys"].values.flat_map { |row| row["pages"].values }
      expect(page_ids.size).to eq(3)
      expect(Page.where(id: page_ids).map(&:flowchart)).to all(eq(Flowcharts::DefaultPageFlowchart.fetch))
      expect(Flowchart.where(customer_id: customer.id)).to be_empty
      expect(build.results).to include("needs" => [])
      expect([journey("record_booking"), journey("review_booking")]).to all(be_launched)
      expect(Entities::Lifecycle.next_states(entity("Booking"), "booking_status", "Requested", audience: "admin")).to eq(%w[Approved Declined])

      report = build_messages.last.body
      expect(report).to include(I18n.t("ai_assistant.subsystems.report.journey_launched", name: "Record a booking"))
      expect(report).not_to include(I18n.t("ai_assistant.subsystems.report.processing"))
      expect(report).not_to match(flowchart_word)
    end

    it "sends a journey for another audience or a step that needs processing back to the model" do
      broken = venue_flows.tap { |flows| flows["journeys"].second["audience"] = "member" }

      calls = run(start, flows_json(broken), flows_json(staff_flows), entities_json)

      expect(calls.second.last[:content]).to include("/journeys/0/steps/0/processing", "/journeys/0/steps/0/values", "/journeys/1/audience")
      expect(journey("review_booking")).to be_launched
    end

    it "leaves an existing domain's skeleton out of the report" do
      create(:entity_domain, customer: customer, name: "Venue Bookings", page_skeleton_key: "calm_clinic")

      run(start, flows_json(staff_flows), entities_json)

      expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.report.title", name: "Venue Bookings"))
      expect(build_messages.last.body).not_to include("Calm clinic")
    end
  end

  it "sends the flows' problems back to the model and builds the repaired flows" do
    broken = venue_flows.deep_dup
    broken["journeys"].second["steps"].first["status_choices"] = %w[Approved Cancelled]

    calls = run(start, flows_json(broken), flows_json, entities_json, apply(log_step))

    expect(calls.second.last[:content]).to include("Cancelled is not a state of Booking.")
    expect(journey("review_booking")).to be_launched
  end

  it "stops before building anything when the flows can't be repaired" do
    build = start

    run(build, "not json", "{}", flows_json(venue_flows.merge("journeys" => [])))

    expect(build.reload).to have_attributes(status: "failed", stage: "journeys")
    expect(build_messages.last.body).to eq(I18n.t("ai_assistant.subsystems.build.flows_failed", name: "Venue Bookings"))
    expect(Entity.where(customer_id: customer.id)).to be_empty
  end

  it "asks the admin once while designing the flows, then designs them with the answer" do
    build = start
    questions = { "questions" => [{ "prompt" => "Do guests need their own record?", "type" => "single", "options" => %w[Yes No] }] }

    run(build, questions.to_json)

    expect(build.reload).to have_attributes(status: "waiting_for_answers", stage: "journeys")
    expect(build.questions.map { |question| question["prompt"] }).to eq(["Do guests need their own record?"])
    expect(build_messages.last.metadata).to include("questions" => build.questions)

    answer = say("Do guests need their own record?\nYes")
    build.update!(status: "running", questions: [], answers: [{ "message_id" => answer.id, "questions" => build.questions }])
    calls = run(build, questions.to_json, flows_json, entities_json, apply(log_step))

    expect(calls.first.last[:content]).to include("Reply: Do guests need their own record?\nYes", "The admin can't be asked again.")
    expect(calls.second.last[:content]).to include("The admin can't be asked again.")
    expect(build.reload.status).to eq("finished")
  end

  it "sends gaps in the entities back to the model before writing any" do
    thin = venue_entities.deep_dup
    thin["entities"].second["attributes"].delete_at(1)

    calls = run(start, flows_json, entities_json(thin), entities_json, apply(log_step))

    expect(calls.third.last[:content]).to include("Booking: add the field Booking date.")
    expect(entity("Booking").property_schema_json.map { |attribute| attribute["name_slug"] }).to include("booking_date")
  end

  it "reuses the existing entity the flows matched by id and reports it" do
    venue = in_domain(create(:entity, customer: customer, name: "Venue", display_label: "Venue",
                                      property_schema: [{ "name" => "Venue name", "name_slug" => "venue_name", "html_type" => "text", "type" => "String" }].to_json))
    input = venue_entities.deep_dup
    input["entities"].shift
    input["entities"].first["attributes"].first["options"] = { "source" => "entity_entries", "entity_id" => venue.id, "label_field" => "venue_name" }

    calls = run(start, flows_json(flows_matching(Venue: venue.id)), entities_json(input), apply(log_step))

    expect(calls.second.last[:content]).to include(
      "reference it with entity_id #{venue.id} and label_field one of venue_name. Don't create it.",
      "- Venue: a reference to Venue (html_type select, options source entity_entries, entity_id #{venue.id}, label_field one of venue_name)."
    )
    expect(Entity.where(customer_id: customer.id, name: "Venue").sole).to eq(venue)
    booking_venue = entity("Booking").property_schema_json.find { |attribute| attribute["name_slug"] == "venue" }
    expect(booking_venue.dig("config", "entity_id")).to eq(venue.id.to_s)
    expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.report.entity_reused", name: "Venue"))
  end

  it "lists only the domain's own entities to the flows and sends an entity of another domain back" do
    venue = in_domain(create(:entity, customer: customer, name: "Venue", display_label: "Venue"))
    elsewhere = in_domain(create(:entity, customer: customer, name: "Room", display_label: "Room"), "Facilities")

    calls = run(start, flows_json(flows_matching(Venue: elsewhere.id)), flows_json, entities_json, apply(log_step))

    expect(calls.first.last[:content]).to include("## Entities the Venue Bookings domain already has (id: name)\n- #{venue.id}: Venue",
                                                  "Design every journey of the Venue Bookings domain now, in this one reply")
    expect(calls.first.last[:content]).not_to include("#{elsewhere.id}: Room")
    expect(calls.second.last[:content]).to include("Object Venue: entity_id #{elsewhere.id} is not one of the Venue Bookings domain's entities listed")
    expect(build_messages.last.body).not_to include(I18n.t("ai_assistant.subsystems.report.entity_reused", name: "Room"))
  end

  it "creates a new entity beside one that only shares its name" do
    other = create(:entity, customer: customer, name: "Venue", display_label: "Venue",
                            property_schema: [{ "name" => "Venue name", "name_slug" => "venue_name", "html_type" => "text", "type" => "String" }].to_json)

    run(start, flows_json, entities_json, apply(log_step))

    expect(Entity.where(customer_id: customer.id, name: "Venue").count).to eq(2)
    booking_venue = entity("Booking").property_schema_json.find { |attribute| attribute["name_slug"] == "venue" }
    expect(booking_venue.dig("config", "entity_id")).not_to eq(other.id.to_s)
  end

  it "gives the customer its own entity when the shared one the flows matched lacks what they need" do
    shared = in_domain(create(:entity, :shared, name: "Booking", display_label: "Booking", property_schema: [].to_json))

    run(start, flows_json(flows_matching(Booking: shared.id)), entities_json, apply(log_step))

    expect(entity("Booking").property_schema_json.map { |attribute| attribute["name_slug"] }).to include("booking_status")
    expect(shared.reload.property_schema_json).to eq([])
    expect(journey("review_booking")).to be_launched
  end

  it "sends an entities reply that breaks the create_entity contract back to the model" do
    broken = venue_entities.deep_dup
    broken["entities"].first["attributes"] = nil

    calls = run(start, flows_json, entities_json(broken), entities_json, apply(log_step))

    expect(calls.third.last[:content]).to include("/entities/0/attributes")
    expect(journey("record_booking")).to be_launched
  end

  it "stops when an existing entity lacks what the flows need" do
    booking = in_domain(create(:entity, customer: customer, name: "Booking", display_label: "Booking", property_schema: [].to_json))
    build = start

    run(build, flows_json(flows_matching(Booking: booking.id)))

    expect(build.reload).to have_attributes(status: "failed", stage: "entities")
    expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.build.entity_gaps", name: "Booking"))
    expect(build_messages.last.body).not_to include("add the field")
    expect(Journey.for_customer(customer.id)).to be_empty
  end

  it "stops when the entities can't be repaired without listing the problems" do
    build = start
    build.update!(stage: "entities", results: { "flows" => venue_flows })

    run(build, *(["not json"] * AiAssistant::Subsystems::AuthorEntities::ATTEMPTS))

    expect(build.reload).to have_attributes(status: "failed", stage: "entities")
    expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.build.entities_failed"))
    expect(build_messages.last.body).not_to include(AiAssistant::Subsystems::RepairLoop::NOT_JSON)
  end

  describe "a workflow that can't be finished" do
    let(:assembly_error) { "Step 2: no launched page for Members." }
    let(:launch_error) { "Book a venue: the page for Admins doesn't add new records." }

    def break_workflows!
      allow(AiAssistant::Subsystems::AssembleJourney).to receive(:call).and_wrap_original do |original, **args|
        next original.call(**args) unless args[:journey]["key"] == "review_booking"

        AiAssistant::Subsystems::AssembleJourney::Result.new(ok: false, pages: {}, errors: [assembly_error])
      end
      allow(Journeys::Activities::Launch).to receive(:call) do |journey:|
        Journeys::Activities::Launch::Result.new(ok: false, journey: journey, errors: [launch_error])
      end
    end

    it "reports it to a customer admin in plain words, without the page or journey detail" do
      break_workflows!
      build = start

      run(build, flows_json, entities_json, apply(log_step))

      report = build_messages.last.body
      expect(report).to include(
        I18n.t("ai_assistant.subsystems.report.journey_failed", name: "Review a booking",
                                                                 errors: I18n.t("ai_assistant.subsystems.build.processing_unwritten")),
        I18n.t("ai_assistant.subsystems.report.journey_draft", name: "Record a booking",
                                                                reasons: I18n.t("ai_assistant.subsystems.build.draft_needs_support"))
      )
      expect(report).not_to include(assembly_error, launch_error)
      expect(report).not_to match(/journey|page skeleton|\bentit/i)
    end

    context "for the platform owner" do
      let(:user) { owner }

      it "reports the detail" do
        break_workflows!
        build = start

        run(build, flows_json, entities_json, apply(log_step))

        expect(build_messages.last.body).to include(assembly_error, launch_error)
      end
    end
  end

  context "for the platform owner" do
    let(:user) { owner }

    it "builds straight through without asking the owner to approve the flows" do
      build = start

      run(build, flows_json, entities_json, apply(log_step))

      expect(build.reload).to have_attributes(status: "finished", stage: "report", questions: [])
      expect(build.answers).to be_empty
      expect(build_messages.filter_map { |message| message.metadata["questions"] }).to be_empty
      expect(journey("record_booking")).to be_launched
    end

    it "includes the last problem when the flows can't be repaired" do
      build = start

      run(build, "not json", "{}", flows_json(venue_flows.merge("journeys" => [])))

      expect(build.reload).to have_attributes(status: "failed", stage: "journeys")
      expect(build_messages.last.body).to include(
        I18n.t("ai_assistant.subsystems.build.flows_failed", name: "Venue Bookings"),
        "/journeys:"
      )
    end

    it "includes the last problem when the entities can't be repaired" do
      build = start
      build.update!(stage: "entities", results: { "flows" => venue_flows })

      run(build, *(["not json"] * AiAssistant::Subsystems::AuthorEntities::ATTEMPTS))

      expect(build.reload).to have_attributes(status: "failed", stage: "entities")
      expect(build_messages.last.body).to include(
        I18n.t("ai_assistant.subsystems.build.entities", name: "Venue Bookings"),
        AiAssistant::Subsystems::RepairLoop::NOT_JSON
      )
    end
  end

  it "retries later when the AI service can't be reached" do
    build = start
    clear_enqueued_jobs

    expect { run(build, { outcome: :unreachable }) }
      .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id).at(be_within(2.seconds).of(15.seconds.from_now))

    expect(build.reload).to have_attributes(status: "running", stage: "journeys")
    expect(build.results["provider_retries"]).to eq(1)
    expect(build_messages).to be_empty

    run(build, flows_json, entities_json, apply(log_step))

    expect(build.reload.status).to eq("finished")
    expect(build.results).not_to include("provider_retries")
  end

  it "waits longer before each later retry" do
    build = start
    build.update!(stage: "journeys", results: { "provider_retries" => 2 })
    clear_enqueued_jobs

    expect { run(build, { outcome: :unreachable }) }
      .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id).at(be_within(2.seconds).of(3.minutes.from_now))
    expect(build.reload.results["provider_retries"]).to eq(3)
  end

  it "stops after the provider retries run out" do
    build = start
    build.update!(stage: "journeys", results: { "provider_retries" => 3 })

    run(build, { outcome: :unreachable })

    expect(build.reload).to have_attributes(status: "failed", stage: "journeys")
    expect(build_messages.last.body).to eq(I18n.t("ai_assistant.subsystems.build.provider_unavailable", name: "Venue Bookings"))
  end

  it "starts the provider retry count again after a stage completes" do
    build = start
    clear_enqueued_jobs

    expect { run(build, { outcome: :unreachable }) }
      .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id).at(be_within(2.seconds).of(15.seconds.from_now))
    expect(build.reload.results["provider_retries"]).to eq(1)

    clear_enqueued_jobs
    expect { run(build, flows_json, { outcome: :unreachable }) }
      .to have_enqueued_job(AiAssistant::SubsystemBuildJob).with(build.id).at(be_within(2.seconds).of(15.seconds.from_now))

    expect(build.reload).to have_attributes(status: "running", stage: "entities")
    expect(build.results["provider_retries"]).to eq(1)
  end

  describe "with two form pages to process" do
    let(:decision_name) { "Review a booking: Approve or decline" }
    let(:flows) do
      venue_flows.deep_dup.tap { |raw| raw["journeys"].second["steps"].first["processing"] = "Note who made the decision." }
    end

    def clarify(prompt) = { intent: "clarify", reply: "One thing first.", questions: [{ "prompt" => prompt, "type" => "text" }] }.to_json

    def processing_for?(messages, name) = messages.last[:content].include?(%(named "#{name}"))

    def wait_until(seconds = 5)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
      sleep(0.02) until yield || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
    end

    it "writes both at the same time" do
      build = start
      together = Concurrent::CyclicBarrier.new(2)
      met = Queue.new
      replies = [flows_json(flows), entities_json]
      chat = lambda do |_messages, **|
        text = replies.shift
        unless text
          met << together.wait(5)
          text = apply(log_step)
        end
        { outcome: :success, text: text, raw: {} }
      end

      described_class.call(build: build.reload, chat: chat)

      expect(Array.new(met.size) { met.pop }).to eq([true, true])
      expect(build.reload.status).to eq("finished")
      expect(build.results["processing"].values.pluck("status", "bound")).to eq([["created", true], ["created", true]])
    end

    it "asks their questions in the pages' order, whichever asks first" do
      build = start
      replies = [flows_json(flows), entities_json]
      chat = lambda do |messages, **|
        text = replies.shift
        if text.nil? && processing_for?(messages, processing_name)
          wait_until { AiAssistant::SubsystemBuild.find(build.id).results.dig("processing", decision_name, "status") == "asking" }
          text = clarify("Who hears about new bookings?")
        end
        { outcome: :success, text: text || clarify("Who makes the decision?"), raw: {} }
      end

      described_class.call(build: build.reload, chat: chat)

      expect(build.reload).to have_attributes(status: "waiting_for_answers", stage: "processing")
      expect(build.questions.pluck("prompt")).to match([include("Who hears about new bookings?"), include("Who makes the decision?")])
    end
  end

  it "asks the questions it already has instead of retrying when a later processing step can't reach the AI service" do
    flows = venue_flows.deep_dup
    flows["journeys"].second["steps"].first["processing"] = "Note who made the decision."
    build = start
    clear_enqueued_jobs
    clarify = { intent: "clarify", reply: "One thing first.",
                questions: [{ "prompt" => "Who should hear about new bookings?", "type" => "text" }] }.to_json

    expect { run(build, flows_json(flows), entities_json, clarify, { outcome: :unreachable }) }
      .not_to have_enqueued_job(AiAssistant::SubsystemBuildJob)

    expect(build.reload).to have_attributes(status: "waiting_for_answers", stage: "processing")
    expect(build.questions.sole["prompt"]).to include("Who should hear about new bookings?")
    expect(build.results).not_to include("provider_retries")

    answer = say("Who should hear about new bookings?\nThe bookings team")
    build.update!(status: "running", questions: [], answers: [{ "message_id" => answer.id, "questions" => build.questions }])
    run(build, apply(log_step), apply(log_step))

    expect(build.reload.status).to eq("finished")
    expect(build.results["processing"].values.pluck("status")).to eq(%w[created created])
  end

  it "stops when the provider rejects the request" do
    build = start

    run(build, { outcome: :configuration_error })

    expect(build.reload).to have_attributes(status: "failed", stage: "journeys")
    expect(build_messages.last.body).to eq(I18n.t("ai_assistant.subsystems.build.provider_rejected", name: "Venue Bookings"))
  end

  it "stops at the next item once the build is cancelled" do
    build = start
    chat = lambda do |_messages, **|
      AiAssistant::SubsystemBuild.where(id: build.id).update_all(status: "cancelled")
      { outcome: :success, text: flows_json, raw: {} }
    end

    described_class.call(build: build.reload, chat: chat)

    expect(build.reload).to have_attributes(status: "cancelled", stage: "domain")
    expect(build_messages).to be_empty
  end

  it "stops between repair attempts once cancelled" do
    build = start
    calls = 0
    chat = lambda do |_messages, **|
      calls += 1
      AiAssistant::SubsystemBuild.where(id: build.id).update_all(status: "cancelled")
      { outcome: :success, text: "not json", raw: {} }
    end

    described_class.call(build: build.reload, chat: chat)

    expect(calls).to eq(1)
    expect(build.reload).to have_attributes(status: "cancelled", stage: "domain")
    expect(build_messages).to be_empty
  end

  it "keeps no pages of a journey the worker died assembling, so the build runs again without building it twice" do
    build = start
    allow(AiAssistant::Subsystems::AssembleJourney).to receive(:call).and_wrap_original do |original, **args|
      original.call(**args).tap { raise "worker died" }
    end
    run(build, flows_json, entities_json)

    expect(build.reload).to have_attributes(status: "failed", stage: "pages")
    expect(build.results["journeys"]).to be_blank
    expect(Page.where(customer_id: customer.id)).to be_empty
    expect(Journey.for_customer(customer.id)).to be_empty

    allow(AiAssistant::Subsystems::AssembleJourney).to receive(:call).and_call_original
    build.update!(status: "running", results: build.results.except("error"))
    run(build, apply(log_step))

    expect(build.reload.status).to eq("finished")
    expect(Journey.for_customer(customer.id).pluck(:key)).to contain_exactly("record_booking", "review_booking")
    expect(Page.where(customer_id: customer.id).count).to eq(3)
  end

  it "rewrites the processing a worker died writing by its recorded id when the build runs again" do
    build = start
    allow(FlowchartDefinitions::Assistant::Processor).to receive(:call).and_wrap_original do |original, **args|
      original.call(**args).tap { raise "worker died" }
    end
    run(build, flows_json, entities_json, apply(log_step))
    written = Flowchart.find_by!(customer_id: customer.id, name: processing_name)
    expect(build.reload.results.dig("processing", processing_name)).to eq("flowchart_id" => written.id)
    twin = create(:flowchart, customer: customer, name: processing_name)

    allow(FlowchartDefinitions::Assistant::Processor).to receive(:call).and_call_original
    build.update!(status: "running", results: build.results.except("error"))
    run(build, apply(log_step))

    expect(build.reload.status).to eq("finished")
    expect(build.results.dig("processing", processing_name)).to include("status" => "created", "flowchart_id" => written.id, "bound" => true)
    expect(Flowchart.where(customer_id: customer.id, name: processing_name).pluck(:id)).to contain_exactly(written.id, twin.id)
  end

  it "stops a build whose user may no longer build here" do
    build = start
    build.update_column(:user_id, create(:user, :member, customer: customer).id)

    run(build)

    expect(build.reload).to have_attributes(status: "failed")
    expect(build.results["error"]).to eq("unauthorized")
    expect(build_messages.last.body).to eq(I18n.t("ai_assistant.subsystems.build.unauthorized", name: "Venue Bookings"))
  end

  it "reports an unexpected failure and keeps what it built" do
    build = start
    allow(Pages::Activities::BindFlowchart).to receive(:call).and_raise(RuntimeError, "boom")

    run(build, flows_json, entities_json, apply(log_step))

    expect(build.reload).to have_attributes(status: "failed", stage: "binding")
    expect(build_messages.last.body).to eq(I18n.t("ai_assistant.subsystems.build.unexpected", name: "Venue Bookings"))
    expect(entity("Booking")).to be_present
  end

  it "reports a refused page change with the reasons any admin may read" do
    build = start
    refused = Pages::Activities::BindFlowchart::Result.new(ok: false, page: nil, errors: ["Flowchart step detail"], reasons: ["Plain reason"])
    allow(Pages::Activities::BindFlowchart).to receive(:call).and_return(refused)

    run(build, flows_json, entities_json, apply(log_step))

    expect(build_messages.last.body).to include("Plain reason")
    expect(build_messages.last.body).not_to include("Flowchart step detail")
    expect(journey("record_booking")).to be_draft
  end

  describe "guest journeys and Payments" do
    def guest_flows
      venue_flows.deep_dup.tap do |raw|
        raw["journeys"] << { "key" => "offer_venue", "name" => "Offer a venue", "audience" => "public",
                             "steps" => [{ "key" => "venue", "kind" => "create", "object" => "Venue", "label" => "Venue details",
                                           "fields" => ["Venue name"] }] }
      end
    end

    def enable_payments!(for_customer)
      enable_module!("payment", for_customer, name: "Payments").tap { |fm| fm.update!(handoff_enabled: true) }
    end

    def run_charity(build)
      run(build, flows_json(charity_flows), entities_json(charity_entities), apply(log_step))
    end

    it "launches a guest journey while sign-up is off" do
      expect(Authentication::Settings.for(customer.id).signup_enabled?).to be(false)
      build = start
      run(build, flows_json(guest_flows), entities_json, apply(log_step))

      expect(journey("offer_venue")).to be_launched
      expect(build_messages.last.body).not_to include(I18n.t("operations.journeys.sign_up_disabled"))
    end

    it "keeps a paying journey draft until Payments is set up for this workspace" do
      build = start(charity_brief)
      run_charity(build)

      expect(journey("add_campaign")).to be_launched
      expect(journey("give_donation")).to be_draft
      expect(build.reload.results.dig("launch", "give_donation", "blockers"))
        .to eq([I18n.t("ai_assistant.subsystems.build.payments_unavailable")])
      expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.build.payments_unavailable"))
    end

    it "launches a paying journey when Payments is set up for this workspace" do
      enable_payments!(customer)
      build = start(charity_brief)
      run_charity(build)

      expect(journey("give_donation")).to be_launched
    end

    it "does not treat another workspace's Payments as this workspace's" do
      enable_payments!(create(:customer))
      build = start(charity_brief)
      run_charity(build)

      expect(journey("give_donation")).to be_draft
      expect(build.reload.results.dig("launch", "give_donation", "blockers"))
        .to eq([I18n.t("ai_assistant.subsystems.build.payments_unavailable")])
    end

    it "blocks a paying sign-up journey on both sign-up-disabled and payments-unavailable" do
      enable_module!("authentication", customer, name: "Authentication")
        .set_extendable_model!(EntityDefinitions::Capabilities::PERSON_MODEL, true)
      record = start(donor_brief)
      record.update!(results: { "flows" => donor_flows, "needs" => [],
                                "journeys" => { "give_donation" => { "id" => 1 } } })

      expect(described_class.new(build: record.reload).send(:launch_blockers, "give_donation")).to eq([
        I18n.t("operations.journeys.sign_up_disabled"),
        I18n.t("ai_assistant.subsystems.build.payments_unavailable")
      ])
    end
  end

  it "asks and reports in Chinese without saying flowchart" do
    I18n.with_locale(:"zh-CN") do
      build = start
      run(build, flows_json, entities_json, apply(log_step))

      expect(build.reload.status).to eq("finished")
      expect(build_messages.last.body).to include(I18n.t("ai_assistant.subsystems.report.title", name: "Venue Bookings"))
      expect(build_messages.map(&:body).join).not_to match(flowchart_word)
    end
  end
end
