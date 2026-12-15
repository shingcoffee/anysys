# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AuthorProcessing do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: admin) }
  let(:entity) { create(:entity, :with_name_status_schema, customer: customer, name: "Booking") }
  let(:page) { AiAssistant::Assistant::GeneratePage.call(entity: entity, customer: customer).page }
  let(:name) { "Record a booking: Booking details" }
  let(:need) do
    { "name" => name, "journey" => "record_booking", "step" => "booking", "audience" => "admin",
      "entity" => entity.name, "entity_id" => entity.id, "purpose" => "Save the booking.", "values" => [] }
  end

  before do
    create(:ai_assistant_message, conversation: conversation, customer: customer, role: "user", body: "Build bookings.")
  end

  def build_for(results: {}, status: "running")
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: admin,
                                        status: status, stage: status == "running" ? "processing" : "report",
                                        results: results)
  end

  def step(id, action)
    { "id" => id, "type" => "process", "label" => action, "steps" => [{ "action" => action, "config" => {} }] }
  end

  def reply(flowchart_id: nil)
    processes = [
      { "id" => "p1", "type" => "process", "label" => "build_contract",
        "steps" => [{ "action" => "build_contract", "config" => { "contractClass" => "EntityEntryContract", "modelVariable" => "model" } }] },
      step("p2", "validate_contract"), step("p3", "save_model")
    ]
    ids = ["start_1", *processes.map { |process| process["id"] }, "end_1"]
    flowchart = { "id" => flowchart_id, "name" => "Model chose this name",
                  "elements" => [{ "id" => "start_1", "type" => "start", "label" => "Start" }, *processes,
                                 { "id" => "end_1", "type" => "end", "label" => "End" }],
                  "connections" => ids.each_cons(2).map { |from, to| { "from" => from, "to" => to } } }.compact
    { intent: "apply_flowchart", reply: "Writing it.", updates_confirmed: false, flowchart: flowchart }.to_json
  end

  def author(build, text: reply, **options)
    described_class.call(build: build, need: need, page: page,
                         chat: ->(*, **) { { outcome: :success, text: text, raw: {} } }, **options)
  end

  def named = Flowchart.where(customer_id: customer.id, name: name)

  it "creates the processing under the need's name even when another flowchart already has it" do
    twin = create(:flowchart, customer: customer, name: name)

    result = author(build_for)

    expect(result.status).to eq(:created)
    expect(result.flowchart).not_to eq(twin)
    expect(result.flowchart.name).to eq(name)
    expect(named.count).to eq(2)
  end

  # The model never picks the flowchart it writes: an id it sends for an
  # unrelated flowchart is dropped.
  it "ignores a flowchart id the model sends" do
    other = create(:flowchart, customer: customer, name: "Unrelated")

    result = author(build_for, text: reply(flowchart_id: other.id))

    expect(result.flowchart).not_to eq(other)
    expect(other.reload.name).to eq("Unrelated")
  end

  def write_earlier(domain)
    earlier = build_for
    written = author(earlier).flowchart
    earlier.update!(status: "finished", stage: "report", results: {
      "domain_id" => domain.id, "needs" => [need], "processing" => { name => { "status" => "created", "flowchart_id" => written.id } }
    })
    written
  end

  it "rewrites the processing an earlier build wrote for the same step by its id, not a flowchart sharing its name" do
    domain = create(:entity_domain, customer: customer)
    written = write_earlier(domain)
    twin = create(:flowchart, customer: customer, name: name)
    twin_configuration = twin.reload.configuration

    result = author(build_for(results: { "domain_id" => domain.id }), text: reply(flowchart_id: twin.id))

    expect(result.status).to eq(:created)
    expect(result.flowchart).to eq(written)
    expect(named.pluck(:id)).to contain_exactly(written.id, twin.id)
    expect(twin.reload.configuration).to eq(twin_configuration)
  end

  it "never rewrites, or shows the model, processing another domain's build wrote for a step with the same keys" do
    written = write_earlier(create(:entity_domain, customer: customer, name: "Elsewhere"))
    prompts = []
    chat = lambda do |messages, **|
      prompts << messages.last[:content]
      { outcome: :success, text: reply, raw: {} }
    end

    result = described_class.call(build: build_for(results: { "domain_id" => create(:entity_domain, customer: customer).id }),
                                  need: need, page: page, chat: chat)

    expect(result.flowchart).not_to eq(written)
    expect(prompts.first).not_to include(%("id":#{written.id}))
  end

  it "rewrites the flowchart an interrupted run of this need recorded" do
    build = build_for
    written = author(build).flowchart
    create(:flowchart, customer: customer, name: name)

    result = author(build, written_id: written.id)

    expect(result.flowchart).to eq(written)
    expect(named.count).to eq(2)
  end

  it "reports the written id inside the write's transaction" do
    recorded = []

    result = author(build_for, on_write: ->(id) { recorded << [id, Flowchart.exists?(id)] })

    expect(recorded).to eq([[result.flowchart.id, true]])
  end

  it "lists only the build's entities in the prompt, on the first call and on a repair" do
    venue = create(:entity, customer: customer, name: "Booking venue")
    create(:entity, customer: customer, name: "Unrelated warehouse")
    invalid = JSON.parse(reply).tap { |doc| doc["flowchart"]["elements"][2]["steps"] = [{ "action" => "not_a_real_action" }] }.to_json
    replies = [invalid, reply]
    prompts = []
    chat = lambda do |messages, **|
      prompts << messages.first[:content]
      { outcome: :success, text: replies.shift, raw: {} }
    end
    build = build_for(results: { "entities" => { "Booking" => { "id" => entity.id }, "Booking venue" => { "id" => venue.id } } })

    result = described_class.call(build: build, need: need, page: page, chat: chat)

    expect(result.status).to eq(:created)
    expect(prompts.size).to eq(2)
    expect(prompts).to all(include("Booking venue"))
    expect(prompts).to all(satisfy { |prompt| !prompt.include?("Unrelated warehouse") })
  end

  def scripted(replies, calls)
    lambda do |messages, **|
      calls << messages
      { outcome: :success, text: replies.shift, raw: {} }
    end
  end

  it "asks in the form processing mode, ending with the build request" do
    calls = []

    described_class.call(build: build_for, need: need, page: page, chat: scripted([reply], calls))

    expect(calls.first.first[:content]).to start_with("## Form processing output contract")
    expect(calls.first.first[:content]).not_to include("## Role")
    expect(calls.first.last).to include(role: "user", content: a_string_including("Build request from the sub-system build"))
  end

  it "repairs from the build request, not from the conversation alone" do
    invalid = JSON.parse(reply).tap { |doc| doc["flowchart"]["elements"][2]["steps"] = [{ "action" => "not_a_real_action" }] }.to_json
    calls = []

    result = described_class.call(build: build_for, need: need, page: page, chat: scripted([invalid, reply], calls))

    expect(result.status).to eq(:created)
    repair = calls.last
    expect(repair[-3][:content]).to include("Build request from the sub-system build", need["purpose"])
    expect(repair[-1][:content]).to include(AiAssistant::Assistant::Prompt::Document.read("flowchart_repair"))
  end

  describe "a first reply that is not the document" do
    [
      ["prose", "I will now write the processing for this page."],
      ["a chat turn", { intent: "chat", reply: "", flowchart: nil }.to_json],
      ["no flowchart", { intent: "apply_flowchart", reply: "Done.", flowchart: nil }.to_json]
    ].each do |kind, first|
      it "asks once more when it is #{kind}" do
        calls = []

        result = described_class.call(build: build_for, need: need, page: page, chat: scripted([first, reply], calls))

        expect(result.status).to eq(:created)
        expect(calls.size).to eq(2)
        expect(calls.last[-2]).to eq(role: "assistant", content: first)
        expect(calls.last[-1][:content]).to eq(AiAssistant::Assistant::Prompt::Document.read("subsystem_processing_reformat"))
      end
    end

    it "fails the need when the second reply is not the document either" do
      calls = []

      result = described_class.call(build: build_for, need: need, page: page, chat: scripted(["Not JSON.", "Still not."], calls))

      expect(result.status).to eq(:failed)
      expect(result.errors).to eq([I18n.t("ai_assistant.assistant.extraction_invalid")])
      expect(calls.size).to eq(2)
      expect(named).to be_empty
    end

    it "takes questions without asking again" do
      calls = []
      clarify = { intent: "clarify", reply: "Which address?", questions: [{ prompt: "Which address?", type: "text" }] }.to_json

      result = described_class.call(build: build_for, need: need, page: page, chat: scripted([clarify], calls))

      expect(result.status).to eq(:questions)
      expect(calls.size).to eq(1)
    end
  end

  it "holds the write lock it is given around the write" do
    lock = Monitor.new
    held = []

    author(build_for, write_lock: lock, on_write: ->(_id) { held << lock.mon_owned? })

    expect(held).to eq([true])
  end

  it "rolls the write back when the build was cancelled meanwhile" do
    expect { author(build_for, on_write: ->(_id) { false }) }.to raise_error(AiAssistant::Subsystems::ModelCall::Stopped)
    expect(named).to be_empty
  end
end
