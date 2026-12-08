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
end
