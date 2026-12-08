# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Admin::ThumbnailComponent, type: :component do
  def build_skeleton(**attrs)
    PageSkeleton.new(
      { key: "thumb_style", name: "Thumb", category: "general", frame: "sidebar", tokens: PageSkeletons::Tokens::DEFAULTS }.merge(attrs)
    )
  end

  it "renders the preferred frame with the compact sample inside an inert browser window" do
    render_inline(described_class.new(skeleton: build_skeleton))

    expect(page).to have_css("[data-catalog-thumbnail='true'][aria-hidden='true'][class*='md:aspect-[16/10]']")
    expect(page).to have_css("[inert] [data-page-skeleton-frame='public'][data-page-skeleton-style='thumb_style']")
    expect(page).to have_css("[data-page-skeleton='sidebar']")
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.full_name"))
    expect(page).not_to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.notes"))
    expect(page).to have_css(".from-white")
  end

  it "resolves an automatic frame and fades into a dark backdrop" do
    skeleton = build_skeleton(frame: "auto", tokens: PageSkeletons::Tokens::DEFAULTS.merge("backdrop" => "ink"))
    render_inline(described_class.new(skeleton: skeleton, frame_class: "aspect-[4/5]"))

    expect(page).to have_css("[data-catalog-thumbnail].aspect-\\[4\\/5\\]")
    expect(page).to have_css("[data-page-skeleton='classic']")
    expect(page).to have_css(".from-neutral-950")
  end
end
