# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeleton, type: :model do
  it "accepts a valid catalog row and lists it as active" do
    row = described_class.create!(key: "glass_test", name: "Glass", category: "general", frame: "hero")

    expect(row).to be_persisted
    expect(described_class.active).to eq([row])
    expect(row.frame_key).to eq("hero")
    expect(row.style).to be_a(PageSkeletons::Style)
    expect(row.style.key).to eq("glass_test")
  end

  it "rejects a malformed, reserved or duplicate key" do
    described_class.create!(key: "taken_style", name: "Taken")

    expect(described_class.new(key: "Bad Key", name: "X")).not_to be_valid
    expect(described_class.new(key: "none", name: "X")).not_to be_valid
    expect(described_class.new(key: "taken_style", name: "X")).not_to be_valid
  end

  it "keeps the key immutable after create" do
    row = described_class.create!(key: "keep_key", name: "Keep")
    row.key = "other_key"

    expect(row).not_to be_valid
    expect(row.errors[:key]).to include(I18n.t("page_skeletons.errors.key_immutable"))
  end

  it "uses I18n for display_name only while the stored name still matches English" do
    row = described_class.create!(
      key: "glassmorphism",
      name: "Glassmorphism",
      description: "Best for modern SaaS overlays, lifestyle apps and layered cards on a vivid wash."
    )

    expect(row.display_name).to eq("Glassmorphism")
    I18n.with_locale(:"zh-CN") { expect(row.display_name).to eq("玻璃拟态") }

    row.update!(name: "Frosted cards")
    I18n.with_locale(:"zh-CN") { expect(row.display_name).to eq("Frosted cards") }
  end

  it "hides archived rows from the active scope" do
    live = described_class.create!(key: "live_style", name: "Live", position: 1)
    described_class.create!(key: "old_style", name: "Old", archived: true, position: 0)

    expect(described_class.active).to eq([live])
    expect(described_class.ordered.map(&:key)).to eq(%w[old_style live_style])
  end

  describe ".active_style", :app_cache do
    it "serves active styles from one cached map, refreshed when a row is saved" do
      live = create(:page_skeleton, key: "live_style", name: "Live", frame: "canvas", tokens: { "accent" => "rose" })
      create(:page_skeleton, key: "old_style", archived: true)

      expect(described_class.active_style("live_style")).to eq(live.style)
      expect(count_queries { [described_class.active_style(:live_style), described_class.active_style("old_style"), described_class.active_style("missing")] })
        .to eq(0)
      expect(described_class.active_style("old_style")).to be_nil

      live.update!(name: "Renamed")
      expect(described_class.active_style("live_style").name).to eq("Renamed")

      live.update!(archived: true)
      expect(described_class.active_style("live_style")).to be_nil

      create(:page_skeleton, key: "missing")
      expect(described_class.active_style("missing")).to be_present
    end

    it "is refreshed by a seed sync that inserts styles, and left alone by one that does not" do
      expect(described_class.active_style("glassmorphism")).to be_nil

      PageSkeletons::Seeds.sync!
      expect(described_class.active_style("glassmorphism")).to be_present

      allow(described_class).to receive(:expire_styles).and_call_original
      PageSkeletons::Seeds.sync!
      expect(described_class).not_to have_received(:expire_styles)
    end
  end
end
