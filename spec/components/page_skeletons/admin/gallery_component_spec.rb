# frozen_string_literal: true

require "rails_helper"
require_relative "../../page_skeletons/standins"

RSpec.describe PageSkeletons::Admin::GalleryComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:customer) { create(:customer) }

  def create_skeleton(**attrs)
    PageSkeleton.create!(
      {
        key: "gallery_#{SecureRandom.hex(3)}",
        name: "Gallery Style",
        category: "general",
        frame: "classic",
        tokens: PageSkeletons::Tokens::DEFAULTS,
        position: 0,
        archived: false
      }.merge(attrs)
    )
  end

  def render_gallery(skeletons, **opts)
    render_inline(
      described_class.new(skeletons: skeletons, customer_id: customer.id, query: "", show_archived: false, **opts)
    )
  end

  it "renders responsive catalog cards with a live thumbnail and hover actions" do
    skeleton = create_skeleton(key: "live_gallery", name: "Live Gallery", description: "Calm and clear.")
    render_gallery([skeleton])

    expect(page).to have_css("[data-page-skeletons-gallery]")
    expect(rendered_content).to include("sm:grid-cols-2")
    expect(rendered_content).to include("2xl:grid-cols-4")
    expect(page).to have_css("article[data-catalog-kind='skeleton'][data-skeleton-key='live_gallery'][data-category='general']")
    expect(page).to have_css("[data-catalog-thumbnail] [data-page-skeleton-style='live_gallery'] [data-page-skeleton='classic']")
    expect(page).to have_text("Live Gallery")
    expect(page).to have_text("live_gallery")
    expect(page).to have_text("Calm and clear.")
    expect(page).to have_css("[data-page-skeleton-swatches]")
    expect(page).to have_link(I18n.t("common.actions.edit"))
    expect(page).to have_link(I18n.t("platform_page_skeletons.actions.preview"))
    expect(page).to have_css("a[target='_blank'][rel='noopener']", text: I18n.t("website.platform.preview.open"))
  end

  it "shows the frame, type, and surface as chips" do
    skeleton = create_skeleton(frame: "hero", tokens: PageSkeletons::Tokens::DEFAULTS.merge("type" => "serif", "surface" => "glass"))
    render_gallery([skeleton])

    expect(page).to have_text(I18n.t("page_skeletons.catalog.hero.name"))
    expect(page).to have_text(I18n.t("page_skeletons.tokens.type.values.serif"))
    expect(page).to have_text(I18n.t("page_skeletons.tokens.surface.values.glass"))
  end

  it "counts every category and groups the cards under headings" do
    general = create_skeleton(key: "count_general", category: "general")
    landing = create_skeleton(key: "count_landing", category: "landing")
    render_gallery([general, landing])

    expect(page).to have_css("[data-catalog-filter] a[data-filter-id='all'][aria-current='page']", text: "2")
    expect(page).to have_css("a[data-filter-id='general']", text: "1")
    expect(page).to have_css("a[data-filter-id='landing']", text: "1")
    expect(page).to have_css("a[data-filter-id='mobile']", text: "0")
    expect(page).to have_css("section[data-skeleton-category='general'] h3", text: I18n.t("page_skeletons.categories.general"))
    expect(page).to have_css("section[data-skeleton-category='landing'] h3", text: I18n.t("page_skeletons.categories.landing"))
  end

  it "filters by category while keeping the other counts" do
    general = create_skeleton(key: "only_general", category: "general")
    landing = create_skeleton(key: "only_landing", category: "landing")
    render_gallery([general, landing], category: "landing")

    expect(page).to have_css("a[data-filter-id='landing'][aria-current='page']")
    expect(page).to have_css("a[data-filter-id='general']", text: "1")
    expect(page).to have_css("[data-skeleton-key='only_landing']")
    expect(page).not_to have_css("[data-skeleton-key='only_general']")
    expect(page).not_to have_css("section[data-skeleton-category] h3", text: I18n.t("page_skeletons.categories.landing"))
  end

  it "keeps search and the archived toggle in every filter link" do
    skeleton = create_skeleton(key: "archived_gallery", archived: true, category: "landing")
    render_gallery([skeleton], category: "landing", query: "harbor", show_archived: true)

    expect(page).to have_css("a[aria-current='page']", text: I18n.t("page_skeletons.categories.landing"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.badges.archived"))
    expect(page).to have_field("q", with: "harbor")
    expect(page).to have_css("a[data-filter-id='general'][href*='q=harbor'][href*='archived=1']")
    expect(page).to have_css("a[data-archived-toggle][href*='category=landing']", text: I18n.t("platform_page_skeletons.filters.hide_archived"))
    expect(page).not_to have_css("a[data-archived-toggle][href*='archived=1']")
  end

  it "offers to create a skeleton when the catalog is empty" do
    render_gallery([])

    expect(page).to have_css("[data-module-settings-empty-section]")
    expect(page).to have_text(I18n.t("platform_page_skeletons.index.empty_title"))
    expect(page).to have_link(I18n.t("platform_page_skeletons.index.new"))
  end

  it "explains an empty filter result without a create action" do
    render_gallery([create_skeleton(category: "general")], category: "mobile")

    expect(page).to have_text(I18n.t("platform_page_skeletons.gallery.empty_filtered"))
    expect(page).not_to have_link(I18n.t("platform_page_skeletons.index.new"))
  end
end
