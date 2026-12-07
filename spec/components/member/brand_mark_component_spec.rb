# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::BrandMarkComponent, type: :component do
  it "renders the decorative Sapphire gem on the deep-purple app-icon tile" do
    render_inline(described_class.new)

    tile = page.find("span[data-brand-mark][aria-hidden='true']", visible: :all)
    expect(tile[:class]).to include("size-8", "from-[#3b147a]", "to-[#1e103b]")
    expect(tile).to have_css("svg.h-5[aria-hidden='true']", visible: :all)
  end

  it "scales the tile and the gem together" do
    render_inline(described_class.new(size: :lg))

    expect(page).to have_css("span.size-11 svg.h-7", visible: :all)
  end

  it "rejects unknown sizes" do
    expect { described_class.new(size: :huge) }.to raise_error(KeyError)
  end
end
