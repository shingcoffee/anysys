# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::BrandPanelComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:palette) { PageSkeletons::Palette.for("indigo") }

  it "renders the brand initial tile, title, and sticky public panel" do
    render_inline(
      described_class.new(
        layout: build_layout(key: "spotlight"),
        palette: palette,
        brand_name: "Harbor",
        shell: :public,
        sticky: true
      )
    )
    expect(page).to have_css("[data-page-skeleton-brand-panel]")
    expect(page).to have_text("Harbor")
    expect(page).to have_text("H")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_css(".lg\\:sticky")
    expect(page).to have_css(".lg\\:h-screen")
  end

  it "uses a rounded contained panel in the member shell" do
    render_inline(
      described_class.new(
        layout: build_layout(key: "spotlight"),
        palette: palette,
        brand_name: "Harbor",
        shell: :member
      )
    )
    expect(page).to have_css("aside.rounded-2xl")
    expect(page).not_to have_css(".lg\\:h-screen")
  end

  it "lists what the form asks for, with an estimated duration, when there are no highlights" do
    fields = (1..8).map { |i| build_field(slug: "f#{i}", label: "Field #{i}") }
    layout = build_layout(key: "spotlight", highlights: [], fields: fields)

    render_inline(described_class.new(layout: layout, palette: palette, brand_name: "Harbor", shell: :public))

    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.asks"))
    expect(page).to have_text("Field 6")
    expect(page).not_to have_text("Field 7")
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.more_fields", count: 2))
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 2))
  end

  it "rounds the duration up from the form weight" do
    fields = [build_field(slug: "bio", label: "Bio")]
    profile = build_profile(fields: fields).with(weight: 12)
    layout = build_layout(key: "spotlight", highlights: [], profile: profile)

    render_inline(described_class.new(layout: layout, palette: palette, brand_name: "Harbor", shell: :public))

    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 3))
    expect(page).not_to have_text(I18n.t("comp_page_skeletons.brand.more_fields", count: 0))
  end

  it "shows highlights instead of the asked-fields card" do
    layout = build_layout(key: "spotlight", fields: [build_field(slug: "email", label: "Email")])

    render_inline(described_class.new(layout: layout, palette: palette, brand_name: "Harbor", shell: :public))

    expect(page).to have_text("Find records")
    expect(page).not_to have_text(I18n.t("comp_page_skeletons.brand.asks"))
  end

  it "renders a white title on the dark panel" do
    render_inline(described_class.new(layout: build_layout(key: "spotlight"), palette: palette, brand_name: "Harbor", shell: :public))

    expect(page).to have_css("h1.text-white", text: "Your account")
  end
end
