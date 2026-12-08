# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::FormSummaryComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:palette) { PageSkeletons::Palette.for("indigo") }

  def render_summary(**opts)
    tone = opts.delete(:tone) || :light
    compact = opts.delete(:compact) { false }
    fields = opts.delete(:fields) || [build_field(slug: "email", label: "Email")]
    weight = opts.delete(:weight)
    profile = build_profile(fields: fields, **(weight ? { weight: weight } : {}))
    layout = build_layout(key: "sidebar", highlights: [], profile: profile, fields: fields)
    render_inline(described_class.new(layout: layout, palette: palette, tone: tone, compact: compact))
  end

  it "renders asked-field chips and duration on the brand tone" do
    fields = (1..8).map { |i| build_field(slug: "f#{i}", label: "Field #{i}") }
    render_summary(tone: :brand, fields: fields)

    expect(page).to have_css("[data-page-skeleton-form-summary]")
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.asks"))
    expect(page).to have_text("Field 6")
    expect(page).not_to have_text("Field 7")
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.more_fields", count: 2))
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 2))
  end

  it "renders the light-surface asked card" do
    render_summary(tone: :light)

    expect(page).to have_css("[data-page-skeleton-form-summary]")
    expect(page).to have_text("Email")
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.asks"))
  end

  it "renders compact field-count and duration chips" do
    render_summary(compact: true, fields: [build_field(slug: "a", label: "A"), build_field(slug: "b", label: "B")])

    expect(page).to have_text(I18n.t("comp_page_skeletons.summary.fields", count: 2))
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 1))
    expect(page).not_to have_text(I18n.t("comp_page_skeletons.brand.asks"))
  end

  it "renders nothing when there are no field labels" do
    render_summary(fields: [])

    expect(page).not_to have_css("[data-page-skeleton-form-summary]")
  end

  it "rounds duration up from the form weight" do
    render_summary(fields: [build_field(slug: "bio", label: "Bio")], weight: 12)

    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 3))
  end
end
