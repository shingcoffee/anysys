# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::IconComponent, type: :component do
  it "renders an aria-hidden svg for every catalog icon" do
    PageSkeletons::IconComponent::PATHS.each_key do |name|
      render_inline(described_class.new(name: name))
      expect(page).to have_css("svg[aria-hidden='true'][data-icon='#{name}']")
      expect(page).to have_css("svg path")
    end
  end

  it "falls back to check for an unknown icon" do
    render_inline(described_class.new(name: "not-an-icon"))
    expect(page).to have_css("svg[data-icon='check']")
  end
end
