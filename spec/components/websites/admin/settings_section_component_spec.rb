# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Admin::SettingsSectionComponent, type: :component do
  it "renders an inline settings row labelled by its heading" do
    render_inline(described_class.new(id: "website-settings-seo", heading: "Search appearance", description: "Helper copy")) do
      "<input id='body-field'>".html_safe
    end

    expect(page).to have_css("section#website-settings-seo[aria-labelledby='website-settings-seo-heading']")
    expect(page).not_to have_css("section.card")
    expect(page).not_to have_css("[data-website-theme-picker-target='section']")
    expect(page).not_to have_css(".scroll-mt-24")
    expect(page).to have_css("h2#website-settings-seo-heading.text-sm.font-semibold", text: "Search appearance")
    expect(page).to have_css("p", text: "Helper copy")
    expect(page).to have_css("input#body-field")
    expect(page).to have_css("section.grid.lg\\:grid-cols-\\[15rem_minmax\\(0\\,1fr\\)\\]")
  end

  it "merges extra data attributes, skips a blank description, and renders the aside below the heading" do
    render_inline(described_class.new(id: "starter", heading: "Starter", data: { skeleton_replace: "true" })) do |section|
      section.with_aside { "<span data-aside='true'>Extra</span>".html_safe }
      "Body"
    end

    expect(page).to have_css("section#starter[data-skeleton-replace='true']")
    expect(page).not_to have_css("[data-website-theme-picker-target='section']")
    expect(page).not_to have_css("section p")
    expect(page).to have_css("[data-aside='true']", text: "Extra")
  end

  it "stacks the heading above the content and places the aside next to the heading" do
    render_inline(described_class.new(id: "theme", heading: "Themes", description: "Hint", stacked: true, description_id: "theme-hint")) do |section|
      section.with_aside { "<span data-aside='true'>Aside</span>".html_safe }
      "Body"
    end

    expect(page).to have_css("section#theme.px-4.py-6")
    expect(page).not_to have_css("section.grid.lg\\:grid-cols-\\[15rem_minmax\\(0\\,1fr\\)\\]")
    expect(page).to have_css("p#theme-hint", text: "Hint")
    expect(page).to have_css("[data-aside='true']", text: "Aside")
    expect(page).to have_css(".mt-4", text: "Body")
  end
end
