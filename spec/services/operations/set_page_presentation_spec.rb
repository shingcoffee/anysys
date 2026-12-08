# frozen_string_literal: true

require "rails_helper"

RSpec.describe Operations::SetPagePresentation do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }
  let(:owner) { find_or_create_platform_owner }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:context) { Operations::Context.new(customer: customer, actor: admin, channel: "assistant") }
  let!(:page) do
    create(:page, customer: customer, name: "Join", action_key: "student_new", configuration_json: {
      "pages" => [{ "id" => "page_1", "fields" => [
        { "id" => "f1", "property_slug" => "email", "html_type" => "email", "label" => "Email", "placeholder" => "old" }
      ] }],
      "form_settings" => { "modes" => %w[create] },
      "presentation" => { "skeleton" => "classic", "title" => "Keep me", "note" => "Old note" }
    })
  end
  let(:input) do
    { "page_id" => page.id, "skeleton" => "spotlight", "eyebrow" => "Join the library",
      "subtitle" => "Open a membership in a minute.", "note" => "We never share your email.",
      "highlights" => [{ "icon" => "search", "title" => "Search the catalogue", "body" => "Find books across branches." }],
      "fields" => [{ "field" => "email", "placeholder" => "you@example.org", "help_text" => "We send your card here." }] }
  end

  def run(payload = input, ctx: context)
    Operations::Activities::Execute.call(operation: "set_page_presentation", input: payload, context: ctx)
  end

  it "merges provided presentation keys and field copy onto a customer-owned page" do
    outcome = run

    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    stored = page.reload.configuration_json
    expect(stored["presentation"]).to include(
      "skeleton" => "spotlight",
      "eyebrow" => "Join the library",
      "title" => "Keep me",
      "subtitle" => "Open a membership in a minute.",
      "note" => "We never share your email."
    )
    expect(stored["presentation"]["highlights"].first).to include("icon" => "search", "title" => "Search the catalogue")
    email = stored["pages"].first["fields"].first
    expect(email["placeholder"]).to eq("you@example.org")
    expect(email["help_text"]).to eq("We send your card here.")
    expect(outcome.data["page_id"]).to eq(page.id)
  end

  it "is offered to tenant admins and the platform owner alike" do
    [admin, owner].each do |actor|
      expect(described_class.available?(Operations::Context.new(customer: customer, actor: actor, channel: "assistant"))).to be(true)
    end
  end

  it "reports an unknown page id, a missing field, and never says flowchart" do
    missing = run(input.merge("page_id" => page.id + 1000))
    unknown_field = run(input.merge("fields" => [{ "field" => "nope" }]))

    expect(missing.violations.map { |violation| [violation.code, violation.pointer] }).to eq([["page.id_not_found", "/page_id"]])
    expect(unknown_field.violations.map(&:code)).to eq(["page.field_not_found"])
    expect((missing.violations + unknown_field.violations).map(&:message).join).not_to match(/flowchart/i)
  end

  it "merges copy when the page is named by action key and audience" do
    payload = {
      "page" => "student_new", "audience" => "admin",
      "subtitle" => "Open a membership in a minute.", "note" => "We never share your email."
    }

    outcome = run(payload)

    expect(outcome.status).to eq("succeeded"), outcome.violations.map(&:as_json).inspect
    stored = page.reload.configuration_json["presentation"]
    expect(stored["subtitle"]).to eq("Open a membership in a minute.")
    expect(stored["note"]).to eq("We never share your email.")
    expect(stored["skeleton"]).to eq("classic")
    expect(outcome.data["page_id"]).to eq(page.id)
  end

  it "reports an unknown action key without saying flowchart" do
    outcome = run({ "page" => "nope_new", "audience" => "admin", "note" => "Hi" })

    expect(outcome.violations.map { |violation| [violation.code, violation.pointer] }).to eq([["page.not_found", "/page"]])
    expect(outcome.violations.map(&:message).join).not_to match(/flowchart/i)
  end

  it "never uses another customer's action key" do
    create(:page, customer: other, name: "Theirs", action_key: "other_new")

    expect(run({ "page" => "other_new", "audience" => "admin", "note" => "Hi" }).violations.map(&:code)).to eq(["page.not_found"])
  end

  it "never changes a shared page or another customer's page" do
    shared = create(:page, :shared, name: "Shared")
    create(:page, customer: other, name: "Theirs")

    expect(run(input.merge("page_id" => shared.id)).violations.map(&:code)).to eq(["page.id_not_found"])
    expect(run(input.merge("page_id" => Page.find_by!(customer_id: other.id).id)).violations.map(&:code)).to eq(["page.id_not_found"])
  end

  it "forbids a member and another customer's admin" do
    before = page.reload.configuration

    [create(:user, :member, customer: customer), create(:user, :admin, customer: other)].each do |actor|
      ctx = Operations::Context.new(customer: customer, actor: actor, channel: "assistant")
      expect(run(ctx: ctx).status).to eq("forbidden")
    end
    expect(page.reload.configuration).to eq(before)
  end

  it "replays a stored outcome for the same idempotency key" do
    ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant", idempotency_key: "set-presentation-1")
    run(ctx: ctx)

    expect(run(ctx: ctx).replayed).to be(true)
    expect(page.reload.configuration_json["presentation"]["skeleton"]).to eq("spotlight")
  end

  it "stores a page_skeleton override and clears it when domain is sent" do
    style = create(:page_skeleton, key: "glassmorphism", name: "Glassmorphism")

    expect(run(input.merge("page_skeleton" => style.key)).status).to eq("succeeded")
    expect(page.reload.configuration_json["presentation"]["page_skeleton"]).to eq("glassmorphism")

    expect(run({ "page_id" => page.id, "page_skeleton" => "domain" }).status).to eq("succeeded")
    expect(page.reload.configuration_json["presentation"]).not_to have_key("page_skeleton")
  end

  it "reports an unknown page style" do
    outcome = run(input.merge("page_skeleton" => "no_such_style"))

    expect(outcome.violations.map { |violation| [violation.code, violation.pointer] })
      .to eq([["page_skeleton.not_found", "/page_skeleton"]])
  end

  it "reports a refused write as page.presentation_refused" do
    refused = Pages::Activities::ApplyPresentation::Result.new(ok: false, page: page, errors: ["Not today"])
    allow(Pages::Activities::ApplyPresentation).to receive(:call).and_return(refused)

    outcome = run

    expect(outcome.violations.map(&:code)).to eq(["page.presentation_refused"])
    expect(outcome.violations.first.details).to include("page" => "Join", "errors" => "Not today")
  end

  it "returns a dry_run plan without writing" do
    before = page.reload.configuration
    outcome = run(ctx: Operations::Context.new(customer: customer, actor: admin, channel: "assistant", dry_run: true))

    expect(outcome.status).to eq("dry_run")
    expect(outcome.plan).to eq([{ "kind" => "page", "action" => "updated", "name" => page.name }])
    expect(page.reload.configuration).to eq(before)
  end
end
