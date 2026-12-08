# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::SectionIndexComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:palette) { PageSkeletons::Palette.for("indigo") }
  let(:sections) do
    [
      build_section(anchor: "page-section-contact", title: "Contact"),
      build_section(anchor: "page-section-details", title: "Details")
    ]
  end

  it "renders a labelled rail of anchor links" do
    render_inline(described_class.new(sections: sections, palette: palette, variant: :rail))

    expect(page).to have_css("nav[aria-label='#{I18n.t("comp_page_skeletons.sections.aria")}']")
    expect(page).to have_text(I18n.t("comp_page_skeletons.sections.title"))
    expect(page).to have_link("Contact", href: "#page-section-contact")
    expect(page).to have_link("Details", href: "#page-section-details")
    expect(page).to have_css("[data-page-skeleton-section-index='rail']")
  end

  it "renders a horizontal chip row" do
    render_inline(described_class.new(sections: sections, palette: palette, variant: :chips))

    expect(page).to have_css("[data-page-skeleton-section-index='chips']")
    expect(page).to have_link("Contact", href: "#page-section-contact")
    expect(rendered_content).to include("overflow-x-auto")
    expect(rendered_content).to include("snap-x")
    expect(page).not_to have_text(I18n.t("comp_page_skeletons.sections.title"))
  end

  it "renders nothing when there are fewer than two sections" do
    render_inline(described_class.new(sections: [sections.first], palette: palette, variant: :rail))
    expect(page).not_to have_css("nav")

    render_inline(described_class.new(sections: [], palette: palette, variant: :chips))
    expect(page).not_to have_css("nav")
  end
end
