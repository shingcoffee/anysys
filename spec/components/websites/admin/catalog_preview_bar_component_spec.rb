# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Admin::CatalogPreviewBarComponent, type: :component do
  let(:pages) do
    [{ "title" => "Home", "slug" => "" }, { "title" => "About", "slug" => "about" }]
  end

  def render_bar(**opts)
    render_inline(
      described_class.new(
        name: "Harbor",
        pages: pages,
        current_slug: "about",
        edit_path: "/edit",
        back_path: "/catalog",
        page_path: ->(slug) { "/preview/#{slug}" },
        **opts
      )
    )
  end

  it "labels the switcher as pages by default and marks the current page" do
    render_bar

    expect(page).to have_css("nav[aria-label='#{I18n.t("website.platform.preview.pages")}']")
    expect(page).to have_css("a[aria-current='page'][href='/preview/about']", text: "About")
    expect(page).to have_link(I18n.t("common.actions.edit"), href: "/edit")
  end

  it "accepts a custom switcher label" do
    render_bar(switcher_label: "Layouts")

    expect(page).to have_css("nav[aria-label='Layouts']")
  end

  it "hides the switcher without a page path" do
    render_bar(page_path: nil)

    expect(page).not_to have_css("nav")
  end
end
