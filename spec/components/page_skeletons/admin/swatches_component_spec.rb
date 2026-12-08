# frozen_string_literal: true

require "rails_helper"
require_relative "../../page_skeletons/standins"

RSpec.describe PageSkeletons::Admin::SwatchesComponent, type: :component do
  include PageSkeletonsComponentHelpers

  it "shows a light backdrop dot and the accent dot with screen-reader labels" do
    render_inline(described_class.new(style: build_style(accent: "rose", backdrop: "paper")))

    expect(page).to have_css("[data-page-skeleton-swatches][title='#{I18n.t("platform_page_skeletons.gallery.swatches")}']")
    expect(page).to have_css(".sr-only", text: "#{I18n.t("page_skeletons.tokens.backdrop.values.paper")}, #{I18n.t("page_skeletons.tokens.accent.values.rose")}")
    expect(page).to have_css("span.bg-white")
    expect(page).to have_css("span.bg-rose-500")
  end

  it "shows a dark dot for dark backdrops" do
    render_inline(described_class.new(style: build_style(accent: "teal", backdrop: "midnight")))

    expect(page).to have_css("span.bg-neutral-900")
    expect(page).to have_css("span.bg-teal-500")
  end
end
