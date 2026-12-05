# frozen_string_literal: true

require "rails_helper"

RSpec.describe Operations::SetPageProcessing do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }
  let(:owner) { find_or_create_platform_owner }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:context) { Operations::Context.new(customer: customer, actor: admin, channel: "assistant") }
  let!(:page) { create(:page, customer: customer, action_key: "student_new", audience_admin: true) }
  let!(:processing) { create(:flowchart, :draft, customer: customer, name: "Save and notify") }
  let(:input) { { "page" => "student_new", "audience" => "admin", "processing_id" => processing.id } }

  def run(payload = input, ctx: context)
    Operations::Activities::Execute.call(operation: "set_page_processing", input: payload, context: ctx)
  end

  it "sets the processing with that id on the page for a tenant admin" do
    outcome = run

    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    expect(page.reload.flowchart).to eq(processing)
    expect(outcome.data).to eq("page" => "student_new", "audience" => "admin", "processing_id" => processing.id,
                               "processing" => "Save and notify")
  end

  it "sets the processing whose id it is given when another has the same name" do
    twin = create(:flowchart, :draft, customer: customer, name: "Save and notify")

    outcome = run(input.merge("processing_id" => twin.id))

    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    expect(page.reload.flowchart).to eq(twin)
  end

  it "is offered to tenant admins and the platform owner alike" do
    [admin, owner].each do |actor|
      expect(described_class.available?(Operations::Context.new(customer: customer, actor: actor, channel: "assistant"))).to be(true)
    end
  end

  it "accepts the shared default by its id" do
    page.update_column(:flowchart_id, processing.id)
    shared = Flowcharts::DefaultPageFlowchart.fetch

    outcome = run(input.merge("processing_id" => shared.id))

    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    expect(page.reload.flowchart).to eq(shared)
  end

  it "refuses offline processing for a launched page in words any admin may read" do
    page.update_columns(launched: true)
    before = page.reload.flowchart_id

    outcome = run

    expect(outcome.violations.map(&:code)).to eq(["page.processing_refused"])
    expect(outcome.violations.first.message).to include(I18n.t("maint_core.errors.page_launch.submission_process_offline"))
    expect(outcome.violations.map(&:message).join).not_to match(/flowchart/i)
    expect(page.reload.flowchart_id).to eq(before)
  end

  it "gives the platform owner the detailed reasons" do
    owner_context = Operations::Context.new(customer: customer, actor: owner, channel: "assistant")
    result = Pages::Activities::BindFlowchart::Result.new(ok: false, page: page, errors: ["Detailed reason"], reasons: ["Plain reason"])
    allow(Pages::Activities::BindFlowchart).to receive(:call).and_return(result)

    owner_message = run(ctx: owner_context).violations.first.message
    admin_message = run.violations.first.message

    expect(owner_message).to include("Detailed reason")
    expect(admin_message).to include("Plain reason")
    expect(admin_message).not_to include("Detailed reason")
  end

  it "reports an unknown page and unknown processing, listing the processing it has by id" do
    outcome = run(input.merge("page" => "nope_new", "processing_id" => processing.id + 1000))

    expect(outcome.violations.map { |violation| [violation.code, violation.pointer] })
      .to eq([["page.not_found", "/page"], ["processing.id_not_found", "/processing_id"]])
    missing = outcome.violations.last
    expect(missing.details["candidates"]).to include("Save and notify (id #{processing.id})")
    expect(missing.message).to include(I18n.t("operations.violations.processing.id_not_found", id: processing.id + 1000))
    expect(outcome.violations.map(&:message).join).not_to match(/flowchart/i)
  end

  it "says what is missing in Chinese without saying flowchart" do
    I18n.with_locale(:"zh-CN") do
      message = run(input.merge("processing_id" => processing.id + 1000)).violations.sole.message

      expect(message).to include((processing.id + 1000).to_s)
      expect(message).not_to match(/flowchart|流程图/i)
    end
  end

  it "rejects a processing_id that is not an integer" do
    outcome = run(input.merge("processing_id" => processing.name))

    expect(outcome.status).not_to eq("succeeded")
    expect(page.reload.flowchart).not_to eq(processing)
  end

  it "never uses another customer's processing, even by its id" do
    foreign = create(:flowchart, :launched_status, customer: other, name: "Foreign")

    outcome = run(input.merge("processing_id" => foreign.id))

    expect(outcome.violations.map(&:code)).to eq(["processing.id_not_found"])
    expect(outcome.violations.first.details["candidates"].join).not_to include("Foreign")
  end

  it "never uses deleted processing" do
    processing.soft_delete

    expect(run.violations.map(&:code)).to eq(["processing.id_not_found"])
  end

  it "never changes another customer's page" do
    create(:page, customer: other, action_key: "other_new", audience_admin: true)

    expect(run(input.merge("page" => "other_new")).violations.map(&:code)).to eq(["page.not_found"])
  end

  it "forbids a member and another customer's admin" do
    before = page.reload.flowchart_id

    [create(:user, :member, customer: customer), create(:user, :admin, customer: other)].each do |actor|
      ctx = Operations::Context.new(customer: customer, actor: actor, channel: "assistant")
      expect(run(ctx: ctx).status).to eq("forbidden")
    end
    expect(page.reload.flowchart_id).to eq(before)
  end

  it "replays a stored outcome for the same idempotency key" do
    ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant", idempotency_key: "set-page-1")
    run(ctx: ctx)

    expect(run(ctx: ctx).replayed).to be(true)
    expect(page.reload.flowchart).to eq(processing)
  end

  it "returns a dry_run plan without writing" do
    before = page.reload.flowchart_id
    outcome = run(ctx: Operations::Context.new(customer: customer, actor: admin, channel: "assistant", dry_run: true))

    expect(outcome.status).to eq("dry_run")
    expect(outcome.plan).to eq([{ "kind" => "page", "action" => "updated", "name" => page.name }])
    expect(page.reload.flowchart_id).to eq(before)
  end
end
