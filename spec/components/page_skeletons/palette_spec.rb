# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Palette do
  it "returns a complete literal map for every hue" do
    %w[indigo blue emerald rose amber violet teal slate].each do |hue|
      entry = described_class.for(hue)
      expect(entry.brand_panel).to be_a(String)
      expect(entry.brand_panel).to include("bg-")
      expect(entry.eyebrow).to include("text-")
      expect(entry.icon_tile).to include("bg-")
      expect(entry.ring).to include("ring-")
      expect(entry.soft_bg).to include("bg-")
      expect(entry.brand_panel).not_to include("\#{")
      expect(entry.hero_band).to include("bg-gradient-to-br")
      expect(entry.chip).to include("bg-")
      expect(entry.chip_on_brand).to include("bg-")
      expect(entry.index_link).to include("text-")
      expect(entry.hero_band).not_to include("\#{")
      expect(entry.chip).not_to include("\#{")
    end
  end

  it "falls back to indigo for an unknown hue" do
    expect(described_class.for("hotpink")).to eq(described_class.for("indigo"))
    expect(described_class.for(nil)).to eq(described_class.for("indigo"))
  end
end
