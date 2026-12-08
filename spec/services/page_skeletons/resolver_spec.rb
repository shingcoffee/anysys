# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Resolver do
  let(:customer) { create(:customer) }

  def page_with(config, name: "Library card")
    build(:page, customer: customer, entity: entity_declaring(config), name: name, description: "Join us.", configuration: config.to_json)
  end

  # An entity declaring every input slug in +config+, so the audience
  # boundary sees each field as a real attribute.
  def entity_declaring(config)
    slugs = config.to_json.scan(/"property_slug":"([^"]+)"/).flatten.uniq
    schema = slugs.map { |slug| { "name" => slug.titleize, "name_slug" => slug, "type" => "String", "html_type" => "text" } }
    create(:entity, customer: customer, property_schema: schema.to_json)
  end

  def input(slug, html_type = "text", **extra)
    { "id" => slug, "property_slug" => slug, "html_type" => html_type, "label" => slug.titleize, "width" => extra[:width] || "full" }.merge(extra.except(:width).stringify_keys)
  end

  def resolve(config, **kwargs)
    described_class.call(page: page_with(config), **kwargs)
  end

  it "honours an explicit skeleton and falls title/subtitle back to the page" do
    layout = resolve({ "pages" => [{ "fields" => [input("email", "email")] }],
                       "presentation" => { "skeleton" => "document", "eyebrow" => "Join" } })

    expect(layout.key).to eq("document")
    expect(layout.eyebrow).to eq("Join")
    expect(layout.title).to eq("Library card")
    expect(layout.subtitle).to eq("Join us.")
    expect(layout.submit_label_key).to eq("page_skeletons.actions.create")
    expect(layout.split?).to be(false)
  end

  it "never sizes for or names a field the viewer's audience cannot see" do
    schema = [
      { "name" => "Public name", "name_slug" => "public_name", "type" => "String", "html_type" => "text" },
      { "name" => "Admin note", "name_slug" => "admin_note", "type" => "String", "html_type" => "text",
        "visibility" => { "admin" => true, "member" => false, "public" => false } }
    ]
    entity = create(:entity, customer: customer, property_schema: schema.to_json)
    config = { "pages" => [{ "fields" => [input("public_name", source: "entity"), input("admin_note", source: "entity")] }] }
    page = build(:page, customer: customer, entity: entity, configuration: config.to_json)

    public_layout = Current.set(customer: customer, user: nil) { described_class.call(page: page) }
    admin_layout = Current.set(customer: customer, user: create(:user, :admin, customer: customer)) { described_class.call(page: page) }

    expect(public_layout.profile.fields.map(&:slug)).to eq(%w[public_name])
    expect(public_layout.profile.inputs).to eq(1)
    expect(admin_layout.profile.fields.map(&:slug)).to eq(%w[public_name admin_note])
  end

  describe "heading from the page name" do
    def heading_for(name, presentation = nil)
      config = { "pages" => [{ "fields" => [input("email", "email")] }] }
      config["presentation"] = presentation if presentation
      layout = described_class.call(page: page_with(config, name: name))
      [layout.eyebrow, layout.title]
    end

    it "splits a 'Journey: Step' name into eyebrow and title" do
      expect(heading_for("Join the library: Your library account")).to eq(["Join the library", "Your library account"])
    end

    it "keeps a name without a separator as the title" do
      expect(heading_for("Library card")).to eq(["", "Library card"])
    end

    it "drops a duplicated prefix" do
      expect(heading_for("Profile: profile")).to eq(["", "profile"])
    end

    it "does not split on a prefix longer than an eyebrow" do
      name = "#{'A' * 61}: Rest"
      expect(heading_for(name)).to eq(["", name])
    end

    it "leaves the name alone when the presentation sets the heading" do
      expect(heading_for("Join: Account", { "eyebrow" => "Welcome" })).to eq(["Welcome", "Join: Account"])
      expect(heading_for("Join: Account", { "title" => "Hello" })).to eq(["", "Hello"])
    end
  end

  it "picks editorial when there are no inputs and the page is not update-only" do
    layout = resolve({ "pages" => [{ "fields" => [{ "property_type" => "layout", "field_type" => "heading", "content" => "Hi" }] }] })

    expect(layout.key).to eq("editorial")
    expect(layout.form_width).to eq(:wide)
    expect(layout.purpose).to eq(:content)
    expect(layout.intro).to eq([])
    expect(layout.claims_intro?).to be(false)
  end

  it "picks document for an update-only page, even with no inputs" do
    layout = resolve({ "pages" => [{ "fields" => [] }], "form_settings" => { "modes" => %w[update] } })

    expect(layout.key).to eq("document")
    expect(layout.purpose).to eq(:content)
    expect(layout.submit_label_key).to eq("page_skeletons.actions.content")
  end

  it "uses the update purpose when an update-only page has inputs" do
    layout = resolve({ "pages" => [{ "fields" => [input("email", "email")] }], "form_settings" => { "modes" => %w[update] } })

    expect(layout.key).to eq("document")
    expect(layout.purpose).to eq(:update)
    expect(layout.submit_label_key).to eq("page_skeletons.actions.update")
  end

  it "picks stepper when a journey is present and sets the journey rail" do
    journey = build(:journey, customer: customer)
    layout = resolve({ "pages" => [{ "fields" => [input("email", "email")] }] }, journey: journey)

    expect(layout.key).to eq("stepper")
    expect(layout.journey_rail).to be(true)
  end

  it "picks classic for a wizard" do
    layout = resolve({ "pages" => [{ "fields" => [input("a")] }, { "fields" => [input("b")] }] })

    expect(layout.key).to eq("classic")
    expect(layout.journey_rail).to be(false)
  end

  it "picks canvas when three fields share a row, a columns element is present, or weight is over 30" do
    wide_row = resolve({ "pages" => [{ "fields" => [
      input("a", width: "third"), input("b", width: "third"), input("c", width: "third")
    ] }] })
    wide_cols = resolve({ "pages" => [{ "fields" => [
      { "field_type" => "columns", "property_type" => "layout", "columns" => [{ "fields" => [input("a")] }] }
    ] }] })
    heavy = resolve({ "pages" => [{ "fields" => Array.new(31) { |i| input("f#{i}") } }] })

    expect(wide_row.key).to eq("canvas")
    expect(wide_row.form_width).to eq(:wide)
    expect(wide_cols.key).to eq("canvas")
    expect(wide_cols.form_width).to eq(:wide)
    expect(heavy.key).to eq("canvas")
    expect(heavy.form_width).to eq(:wide)
  end

  it "picks sections when two or more named sections sit on a form heavier than 12" do
    fields = [
      { "id" => "sec-a", "property_type" => "layout", "field_type" => "section", "label" => "About you" },
      *Array.new(7) { |i| input("a#{i}") },
      { "id" => "sec-b", "property_type" => "layout", "field_type" => "section", "label" => "About the visit" },
      *Array.new(6) { |i| input("b#{i}") }
    ]
    layout = resolve({ "pages" => [{ "fields" => fields }] })

    expect(layout.key).to eq("sections")
    expect(layout.form_width).to eq(:regular)
    expect(layout.profile.sections.map(&:title)).to eq(["About you", "About the visit"])
  end

  it "keeps a leading heading in the form and the index on the sections layout" do
    fields = [
      { "id" => "head-a", "property_type" => "layout", "field_type" => "heading", "content" => "About you" },
      *Array.new(7) { |i| input("a#{i}") },
      { "id" => "head-b", "property_type" => "layout", "field_type" => "heading", "content" => "Your visit" },
      *Array.new(6) { |i| input("b#{i}") }
    ]
    layout = resolve({ "pages" => [{ "fields" => fields }] })

    expect(layout.key).to eq("sections")
    expect(layout.claims_intro?).to be(false)
    expect(layout.profile.sections.map(&:title)).to eq(["About you", "Your visit"])
  end

  it "picks sidebar for a long single-column form that is not dense enough for canvas" do
    layout = resolve({ "pages" => [{ "fields" => Array.new(19) { |i| input("f#{i}") } }] })

    expect(layout.key).to eq("sidebar")
    expect(layout.form_width).to eq(:regular)
  end

  it "picks cover for a short sign-up without highlights" do
    flowchart = Flowchart.new(uuid: Flowcharts::SignUpPageFlowchart::UUID, customer_id: nil)
    page = page_with({ "pages" => [{ "fields" => [input("email", "email"), input("name")] }] })
    allow(page).to receive(:flowchart).and_return(flowchart)
    layout = described_class.call(page: page)

    expect(layout.key).to eq("cover")
    expect(layout.form_width).to eq(:narrow)
    expect(layout.purpose).to eq(:sign_up)
  end

  it "picks minimal for one to three quick fields with no highlights" do
    layout = resolve({ "pages" => [{ "fields" => [input("email", "email"), input("name")] }] })

    expect(layout.key).to eq("minimal")
    expect(layout.form_width).to eq(:narrow)
    expect(layout.split?).to be(false)
  end

  it "picks spotlight for a short form that is more than three quick fields" do
    layout = resolve({ "pages" => [{ "fields" => Array.new(4) { |i| input("f#{i}") } }] })

    expect(layout.key).to eq("spotlight")
    expect(layout.form_width).to eq(:regular)
    expect(layout.split?).to be(true)
  end

  it "picks hero for a medium-weight form" do
    layout = resolve({ "pages" => [{ "fields" => Array.new(10) { |i| input("f#{i}") } }] })

    expect(layout.key).to eq("hero")
    expect(layout.form_width).to eq(:regular)
  end

  it "detects sign-up from the shared flowchart UUID without creating one" do
    flowchart = Flowchart.new(uuid: Flowcharts::SignUpPageFlowchart::UUID, customer_id: nil)
    page = page_with({ "pages" => [{ "fields" => [input("email", "email")] }] })
    allow(page).to receive(:flowchart).and_return(flowchart)

    expect { described_class.call(page: page) }.not_to change(Flowchart, :count)
    expect(described_class.call(page: page).purpose).to eq(:sign_up)
    expect(described_class.call(page: page).submit_label_key).to eq("page_skeletons.actions.sign_up")
  end

  it "uses continue when the current journey step is not the last progress step" do
    journey = build(:journey, customer: customer)
    current = journey.steps_definition.progress_steps.first
    last = journey.steps_definition.progress_steps.last
    config = { "pages" => [{ "fields" => [input("email", "email")] }] }

    expect(resolve(config, journey: journey, journey_step: current).purpose).to eq(:continue)
    expect(resolve(config, journey: journey, journey_step: last).purpose).to eq(:create)
  end

  it "claims intro on layouts that claim intro" do
    layout = resolve({ "pages" => [{ "fields" => [
      { "property_type" => "layout", "field_type" => "heading", "content" => "Hello" },
      input("email", "email")
    ] }] })

    expect(layout.key).to eq("minimal")
    expect(layout.intro).to eq([{ "type" => "heading", "text" => "Hello" }])
    expect(layout.claims_intro?).to be(true)
  end

  it "tolerates malformed page configuration" do
    layout = resolve({ "pages" => [{ "fields" => ["oops", nil, { "field_type" => "columns", "columns" => "x" }] }, "junk"],
                       "presentation" => "nope" })

    expect(layout.key).to eq("editorial")
    expect(layout.profile.inputs).to eq(0)
  end

  it "keeps a heading in the form when the input it introduces is hidden from the viewer" do
    schema = [
      { "name" => "Salary", "name_slug" => "salary", "type" => "String", "html_type" => "text",
        "visibility" => { "admin" => true, "member" => false, "public" => false } },
      { "name" => "Name", "name_slug" => "name", "type" => "String", "html_type" => "text" }
    ]
    entity = create(:entity, customer: customer, property_schema: schema.to_json)
    config = { "pages" => [{ "fields" => [
      { "property_type" => "layout", "field_type" => "heading", "content" => "Internal band" },
      input("salary", source: "entity"), input("name", source: "entity")
    ] }] }
    page = build(:page, customer: customer, entity: entity, configuration: config.to_json)

    public_layout = Current.set(customer: customer, user: nil) { described_class.call(page: page) }
    admin_layout = Current.set(customer: customer, user: create(:user, :admin, customer: customer)) { described_class.call(page: page) }

    expect(public_layout.intro).to eq([])
    expect(admin_layout.intro).to eq([{ "type" => "heading", "text" => "Internal band" }])
  end

  describe "catalog styles and adaptive frames" do
    def layout_for(config, domain_key: nil)
      page = page_with(config)
      if domain_key
        domain = create(:entity_domain, customer: customer, page_skeleton_key: domain_key)
        EntityDomainMembership.create!(customer: customer, entity_domain: domain, entity: page.entity)
      end
      described_class.call(page: page)
    end

    it "uses a page override, ignores the domain when the page says none, and falls back from an archived key" do
      live = create(:page_skeleton, key: "live_glass", name: "Live", frame: "canvas",
                    tokens: { "accent" => "teal" })
      create(:page_skeleton, key: "old_glass", name: "Old", frame: "minimal", archived: true)
      domain_row = create(:page_skeleton, key: "domain_glass", name: "Domain", frame: "hero")

      override = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }], "presentation" => { "page_skeleton" => live.key } }
      )
      none = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }], "presentation" => { "page_skeleton" => "none" } },
        domain_key: domain_row.key
      )
      archived = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }], "presentation" => { "page_skeleton" => "old_glass" } },
        domain_key: domain_row.key
      )
      domain_default = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }] },
        domain_key: domain_row.key
      )

      expect(override.style.key).to eq("live_glass")
      expect(override.theme["primary_color"]).to eq("teal")
      expect(none.style).to be_nil
      expect(none.theme).to be_nil
      expect(archived.style.key).to eq("domain_glass")
      expect(domain_default.style.key).to eq("domain_glass")
    end

    it "looks up the domain membership for the viewing tenant" do
      style = create(:page_skeleton, key: "tenant_glass", name: "Tenant", frame: "hero")
      page = page_with({ "pages" => [{ "fields" => [input("email", "email")] }] })
      foreign = create(:customer)
      EntityDomainMembership.create!(
        customer: foreign,
        entity_domain: create(:entity_domain, customer: foreign, page_skeleton_key: style.key),
        entity: page.entity
      )

      layout = Current.set(customer: customer) { described_class.call(page: page) }

      expect(layout.style).to be_nil
    end

    it "gives a shared page each rendering tenant's own domain default, never another tenant's" do
      shared_entity = create(:entity, :shared)
      shared_page = build(:page, customer: nil, entity: shared_entity,
                                 configuration: { "pages" => [{ "fields" => [input("email", "email")] }] }.to_json)
      tenant_a = create(:customer)
      tenant_b = create(:customer)
      tenant_c = create(:customer)
      { tenant_a => create(:page_skeleton, key: "tenant_a_style"), tenant_b => create(:page_skeleton, key: "tenant_b_style") }
        .each do |tenant, style|
          domain = create(:entity_domain, customer: tenant, page_skeleton_key: style.key)
          EntityDomainMembership.create!(customer: tenant, entity_domain: domain, entity: shared_entity)
        end

      styles = [tenant_a, tenant_b, tenant_c].map do |tenant|
        Current.set(customer: tenant, user: nil) { described_class.call(page: shared_page).style&.key }
      end
      member_style = Current.set(customer: tenant_b, user: create(:user, :member, customer: tenant_b)) do
        described_class.call(page: shared_page).style&.key
      end

      expect(styles).to eq(["tenant_a_style", "tenant_b_style", nil])
      expect(member_style).to eq("tenant_b_style")
    end

    it "ignores a membership whose domain belongs to another tenant" do
      style = create(:page_skeleton, key: "poisoned_style")
      page = page_with({ "pages" => [{ "fields" => [input("email", "email")] }] })
      foreign_domain = create(:entity_domain, customer: create(:customer), page_skeleton_key: style.key)
      membership = EntityDomainMembership.new(customer: customer, entity_domain: foreign_domain, entity: page.entity)
      membership.save!(validate: false)

      layout = Current.set(customer: customer) { described_class.call(page: page) }

      expect(layout.style).to be_nil
    end

    it "falls back from a preferred minimal frame on a 12-field page and uses preferred canvas on a short form" do
      minimal = create(:page_skeleton, key: "pref_minimal", name: "Mini", frame: "minimal")
      canvas = create(:page_skeleton, key: "pref_canvas", name: "Wide", frame: "canvas")

      heavy = layout_for(
        { "pages" => [{ "fields" => Array.new(12) { |i| input("f#{i}") } }],
          "presentation" => { "page_skeleton" => minimal.key } }
      )
      short = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }],
          "presentation" => { "page_skeleton" => canvas.key } }
      )

      expect(heavy.key).to eq("hero")
      expect(short.key).to eq("canvas")
    end

    it "lets an explicit page frame win and keeps content-only pages editorial" do
      canvas = create(:page_skeleton, key: "pref_canvas_two", name: "Wide", frame: "canvas")

      explicit = layout_for(
        { "pages" => [{ "fields" => [input("email", "email")] }],
          "presentation" => { "skeleton" => "document", "page_skeleton" => canvas.key } }
      )
      content = layout_for(
        { "pages" => [{ "fields" => [{ "property_type" => "layout", "field_type" => "heading", "content" => "Hi" }] }],
          "presentation" => { "page_skeleton" => canvas.key } }
      )

      expect(explicit.key).to eq("document")
      expect(content.key).to eq("editorial")
    end
  end
end
