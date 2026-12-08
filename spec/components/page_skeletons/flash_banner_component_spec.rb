# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::FlashBannerComponent, type: :component do
  it "renders a status banner for notice and an alert banner for alert" do
    render_inline(described_class.new(notice: "Saved.", alert: "Could not save."))
    expect(page).to have_css("[role='status']", text: "Saved.")
    expect(page).to have_css("[role='alert']", text: "Could not save.")
  end

  it "renders nothing when both are blank" do
    render_inline(described_class.new)
    expect(page).not_to have_css("[data-page-skeleton-flash]")
  end
end
