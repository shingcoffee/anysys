# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::FormProfile do
  it "exposes Result members in keyword order for callers" do
    expect(described_class::Result.members).to eq(%i[
      inputs tall_inputs weight max_row_columns columns_elements steps has_inputs
      fields intro sections media max_options
    ])
  end

  def profile_for(config)
    described_class.call(build(:page, configuration: config.to_json))
  end

  def input(slug, html_type, **extra)
    { "id" => slug, "property_slug" => slug, "html_type" => html_type, "field_type" => html_type,
      "label" => slug.titleize, "width" => extra[:width] || "full" }.merge(extra.except(:width).stringify_keys)
  end

  it "weights inputs, counts tall fields, and walks columns plus a top-level fields fallback" do
    result = profile_for(
      "pages" => [{ "fields" => [
        { "property_type" => "layout", "field_type" => "heading", "content" => "Hello" },
        { "property_type" => "layout", "field_type" => "paragraph", "content" => "Welcome." },
        input("email", "email", width: "half"),
        input("name", "text", width: "half"),
        input("bio", "textarea"),
        input("photo", "file"),
        input("choice", "radio", options: [{ "label" => "A" }, { "label" => "B" }, { "label" => "C" }, { "label" => "D" }]),
        { "field_type" => "columns", "property_type" => "layout", "columns" => [
          { "fields" => [input("notes", "rich-text", rows: 6)] }
        ] }
      ] }]
    )

    expect(result.inputs).to eq(6)
    expect(result.weight).to eq(1 + 1 + 2 + 3 + 2 + 3)
    expect(result.tall_inputs).to eq(4)
    expect(result.max_row_columns).to eq(2)
    expect(result.columns_elements).to eq(1)
    expect(result.steps).to eq(1)
    expect(result.has_inputs).to be(true)
    expect(result.fields.map(&:slug)).to eq(%w[email name bio photo choice notes])
    expect(result.intro).to eq([{ "type" => "heading", "text" => "Hello" }, { "type" => "paragraph", "text" => "Welcome." }])
    expect(result.sections).to eq([])
    expect(result.media).to eq(0)
    expect(result.max_options).to eq(4)
  end

  it "collects every heading and section element as a section, including a leading one" do
    result = profile_for("pages" => [{ "fields" => [
      { "id" => "intro-h", "property_type" => "layout", "field_type" => "heading", "content" => "Welcome" },
      { "id" => "sec-a", "property_type" => "layout", "field_type" => "section", "label" => "  About you  " },
      input("name", "text"),
      { "id" => "head-b", "property_type" => "layout", "field_type" => "heading", "content" => "Visit details", "label" => "Fallback" },
      input("notes", "text"),
      { "id" => "head-c", "property_type" => "layout", "field_type" => "heading", "label" => "From label" }
    ] }] )

    expect(result.intro).to eq([{ "type" => "heading", "text" => "Welcome" }])
    expect(result.sections.map { |section| [section.anchor, section.title] }).to eq([
      ["page-section-intro-h", "Welcome"],
      ["page-section-sec-a", "About you"],
      ["page-section-head-b", "Visit details"],
      ["page-section-head-c", "From label"]
    ])
  end

  it "walks columns for sections, media and max_options, and skips blank titles or nil anchors" do
    result = profile_for("pages" => [{ "fields" => [
      input("email", "email"),
      { "id" => "!!!", "property_type" => "layout", "field_type" => "heading", "content" => "No id" },
      { "id" => "blank-title", "property_type" => "layout", "field_type" => "section", "label" => "   " },
      { "field_type" => "columns", "property_type" => "layout", "columns" => [
        { "fields" => [
          { "id" => "Inner Head", "property_type" => "layout", "field_type" => "heading", "content" => "Inside" },
          input("choice", "select", options: [{ "label" => "A" }, { "label" => "B" }]),
          { "id" => "hero-img", "property_type" => "layout", "field_type" => "image" }
        ] },
        { "fields" => [
          input("picks", "checkbox", options: Array.new(6) { |i| { "label" => "O#{i}" } }),
          { "id" => "clip", "property_type" => "layout", "field_type" => "video" }
        ] }
      ] }
    ] }] )

    expect(result.sections.map { |section| [section.anchor, section.title] }).to eq([["page-section-inner-head", "Inside"]])
    expect(result.media).to eq(2)
    expect(result.max_options).to eq(6)
  end

  it "skips a heading or section whose following inputs are all hidden from the viewer" do
    visible = ->(field) { field["property_slug"] != "salary" }
    page = build(:page, configuration: {
      "pages" => [{ "fields" => [
        { "id" => "internal", "property_type" => "layout", "field_type" => "section", "label" => "Internal band" },
        input("salary", "text"),
        { "id" => "public", "property_type" => "layout", "field_type" => "heading", "content" => "Your name" },
        input("name", "text")
      ] }]
    }.to_json)

    hidden = described_class.call(page, visible: visible)
    shown = described_class.call(page)

    expect(hidden.sections.map(&:title)).to eq(["Your name"])
    expect(shown.sections.map(&:title)).to eq(["Internal band", "Your name"])
  end

  it "keeps a heading that has no inputs until the next heading, and one with a visible input after a hidden one" do
    visible = ->(field) { field["property_slug"] != "salary" }
    page = build(:page, configuration: {
      "pages" => [{ "fields" => [
        { "id" => "copy", "property_type" => "layout", "field_type" => "heading", "content" => "Read me" },
        { "id" => "mixed", "property_type" => "layout", "field_type" => "heading", "content" => "Mixed" },
        input("salary", "text"),
        input("name", "text")
      ] }]
    }.to_json)

    result = described_class.call(page, visible: visible)

    expect(result.sections.map(&:title)).to eq(["Read me", "Mixed"])
  end

  it "uses default textarea rows of 3 (weight 2) and drops intro on a wizard" do
    single = profile_for("pages" => [{ "fields" => [input("bio", "textarea")] }])
    wizard = profile_for("pages" => [
      { "fields" => [{ "property_type" => "layout", "field_type" => "heading", "content" => "Hi" }, input("a", "text")] },
      { "fields" => [input("b", "text")] }
    ])
    fallback_page = Page.new
    fallback_page.configuration = { "fields" => [input("email", "email")] }.to_json

    expect(single.weight).to eq(2)
    expect(single.tall_inputs).to eq(1)
    expect(wizard.intro).to eq([])
    expect(wizard.steps).to eq(2)
    expect(described_class.call(fallback_page).inputs).to eq(1)
    expect(described_class.call(fallback_page).fields.first.html_type).to eq("email")
  end

  it "never raises on malformed configuration" do
    expect(described_class.call(build(:page, configuration: { "pages" => [1, "x"] }.to_json)).inputs).to eq(0)
    expect { described_class.call(Object.new) }.not_to raise_error
    expect(described_class.call(Object.new).inputs).to eq(0)
    expect(described_class.call(Object.new).sections).to eq([])
    expect(described_class.call(Object.new).media).to eq(0)
    expect(described_class.call(Object.new).max_options).to eq(0)
  end
end

RSpec.describe PageSkeletons, ".section_anchor" do
  it "parameterizes the field id and returns nil when that is blank" do
    expect(described_class.section_anchor({ "id" => "About You" })).to eq("page-section-about-you")
    expect(described_class.section_anchor({ "id" => "!!!" })).to be_nil
    expect(described_class.section_anchor({ "id" => "" })).to be_nil
    expect(described_class.section_anchor("nope")).to be_nil
  end
end
