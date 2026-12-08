# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Seeds do
  it "defines 74 unique catalog entries with the expected category mix" do
    entries = described_class::ENTRIES
    keys = entries.map { |row| row.fetch("key") }

    expect(entries.size).to eq(74)
    expect(keys.uniq.size).to eq(74)
    expect(entries.count { |row| row["category"] == "general" }).to eq(49)
    expect(entries.count { |row| row["category"] == "landing" }).to eq(8)
    expect(entries.count { |row| row["category"] == "mobile" }).to eq(17)
  end

  it "keeps every entry's tokens, frames and I18n names valid" do
    frames = [PageSkeletons::AUTO, *PageSkeletons::KEYS]
    described_class::ENTRIES.each do |row|
      expect(row.fetch("key")).to match(PageSkeleton::KEY_FORMAT)
      expect(PageSkeleton::RESERVED_KEYS).not_to include(row["key"])
      expect(PageSkeleton::CATEGORIES).to include(row["category"])
      expect(frames).to include(row["frame"])
      expect(PageSkeletons::Tokens.normalize(row["tokens"])).to eq(row["tokens"].stringify_keys.merge(PageSkeletons::Tokens::DEFAULTS) { |_k, given, _default| given })
      expect(I18n.t("page_skeletons.styles.#{row['key']}.name", locale: :en)).to eq(row["name"])
      expect(I18n.t("page_skeletons.styles.#{row['key']}.description", locale: :en)).to eq(row["description"])
      expect(I18n.exists?("page_skeletons.styles.#{row['key']}.name", :"zh-CN")).to be(true)
      expect(I18n.exists?("page_skeletons.styles.#{row['key']}.description", :"zh-CN")).to be(true)
    end
  end

  it "inserts missing keys only and does not overwrite owner edits" do
    described_class.sync!
    expect(PageSkeleton.count).to eq(74)

    glass = PageSkeleton.find_by!(key: "glassmorphism")
    glass.update!(name: "Frosted", description: "Owner copy", frame: "canvas")
    described_class.sync!

    expect(PageSkeleton.count).to eq(74)
    expect(glass.reload).to have_attributes(name: "Frosted", description: "Owner copy", frame: "canvas")
  end

  it "skips a key another sync inserted first instead of raising on the unique index" do
    entry = described_class::ENTRIES.first
    PageSkeleton.create!(entry.merge("name" => "Raced"))

    expect { described_class.sync! }.not_to raise_error
    expect(PageSkeleton.where(key: entry["key"]).pluck(:name)).to eq(["Raced"])
    expect(PageSkeleton.find_by!(key: "glassmorphism").tokens).to eq(
      described_class::ENTRIES.find { |row| row["key"] == "glassmorphism" }["tokens"]
    )
  end
end
