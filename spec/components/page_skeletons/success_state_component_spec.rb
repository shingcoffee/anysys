# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::SuccessStateComponent, type: :component do
  it "renders the icon, headline, message, and restart link" do
    render_inline(described_class.new(message: "We saved your response.", restart_url: "/pages/1"))
    expect(page).to have_css("[data-page-skeleton-success] svg[aria-hidden='true']")
    expect(page).to have_css("h2", text: "You're all set")
    expect(page).to have_text("We saved your response.")
    expect(page).to have_link("Submit another response", href: "/pages/1")
  end

  it "omits the restart link when no restart_url is given" do
    render_inline(described_class.new(message: "Done"))
    expect(page).to have_text("You're all set")
    expect(page).not_to have_link("Submit another response")
  end
end
