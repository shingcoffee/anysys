# frozen_string_literal: true

require "rails_helper"
require_relative "../../page_skeletons/standins"

RSpec.describe PageSkeletons::Admin::PreviewComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:customer) { create(:customer) }
  let(:skeleton) do
    PageSkeleton.create!(
      key: "preview_gallery",
      name: "Preview Gallery",
      category: "general",
      frame: "spotlight",
      tokens: PageSkeletons::Tokens::DEFAULTS
    )
  end

  it "renders the catalog preview bar with a frame switcher above the live frame" do
    layout = PageSkeletons::PreviewLayout.call(skeleton: skeleton, frame: "classic")
    render_inline(
      described_class.new(
        skeleton: skeleton,
        layout: layout,
        frame: "classic",
        frames: ["auto", *PageSkeletons::KEYS],
        customer_id: customer.id
      )
    )

    expect(page).to have_css("[data-page-skeleton-preview]")
    expect(page).to have_text(I18n.t("website.platform.preview.badge"))
    expect(page).to have_text("Preview Gallery")
    expect(page).to have_css("nav[aria-label='#{I18n.t("platform_page_skeletons.preview.frames")}'] a", count: PageSkeletons::KEYS.size + 1)
    expect(page).to have_css("a[aria-current='page']", text: I18n.t("page_skeletons.catalog.classic.name"))
    expect(page).to have_css("a[href$='/preview?frame=hero']", text: I18n.t("page_skeletons.catalog.hero.name"))
    expect(page).to have_link(I18n.t("common.actions.edit"), href: "/#{customer.id}/admin/maintenance/platform/page_skeletons/preview_gallery/edit")
    expect(page).to have_link(I18n.t("website.platform.preview.back"), href: "/#{customer.id}/admin/maintenance/platform/page_skeletons")
    expect(page).to have_css("[data-page-skeleton='classic']")
    expect(page).to have_css("[data-page-skeleton-style='preview_gallery']")
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.full_name"))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.notes"))
  end

  it "renders only the live frame in embed mode" do
    layout = PageSkeletons::PreviewLayout.call(skeleton: skeleton, frame: "classic")
    render_inline(
      described_class.new(skeleton: skeleton, layout: layout, frame: "classic", frames: ["auto"], customer_id: customer.id, embed: true)
    )

    expect(page).to have_css("[data-page-skeleton='classic']")
    expect(page).not_to have_text(I18n.t("website.platform.preview.badge"))
    expect(page).not_to have_css("nav[aria-label='#{I18n.t("platform_page_skeletons.preview.frames")}']")
  end
end
