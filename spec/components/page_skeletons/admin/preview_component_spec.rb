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

  it "renders a frame switcher and the live frame around the sample form" do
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
    expect(page).to have_css("nav[aria-label='#{I18n.t("platform_page_skeletons.preview.frames")}']")
    expect(page).to have_css("a[aria-current='page']", text: I18n.t("page_skeletons.catalog.classic.name"))
    expect(page).to have_css("[data-page-skeleton='classic']")
    expect(page).to have_css("[data-page-skeleton-style='preview_gallery']")
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.full_name"))
  end
end
