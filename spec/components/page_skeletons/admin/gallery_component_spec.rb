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

  it "renders a responsive gallery of skeleton cards" do
    skeleton = create_skeleton(key: "live_gallery", name: "Live Gallery", source_style: "spotlight")
    render_inline(
      described_class.new(skeletons: [skeleton], customer_id: customer.id, query: "", show_archived: false)
    )
    expect(page).to have_css("[data-page-skeletons-gallery]")
    expect(rendered_content).to include("sm:grid-cols-2")
    expect(rendered_content).to include("2xl:grid-cols-4")
    expect(page).to have_text("Live Gallery")
    expect(page).to have_text("live_gallery")
    expect(page).to have_text("spotlight")
    expect(page).to have_link(I18n.t("common.actions.edit"))
    expect(page).to have_link(I18n.t("platform_page_skeletons.actions.preview"))
  end

  it "marks the current category tab and the archived badge" do
    skeleton = create_skeleton(key: "archived_gallery", archived: true, category: "landing")
    render_inline(
      described_class.new(
        skeletons: [skeleton],
        customer_id: customer.id,
        category: "landing",
        query: "harbor",
        show_archived: true
      )
    )
    expect(page).to have_css("a[aria-current='page']", text: I18n.t("page_skeletons.categories.landing"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.badges.archived"))
    expect(page).to have_field("q", with: "harbor")
  end
end
