# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Presentation do
  it "sanitizes strings, unknown skeletons, highlight caps, blank titles and unknown icons" do
    page = build(:page, configuration: {
      "presentation" => {
        "skeleton" => "neon",
        "eyebrow" => "  Join the library  ",
        "title" => "A" * 200,
        "subtitle" => nil,
        "note" => "  We never share your email.  ",
        "highlights" => [
          { "icon" => "search", "title" => "Search", "body" => "Find books." },
          { "icon" => "nope", "title" => "  Hello  ", "body" => "B" * 200 },
          { "title" => "" },
          { "icon" => "gift", "title" => "One" },
          { "icon" => "star", "title" => "Two" },
          { "icon" => "heart", "title" => "Dropped" }
        ]
      }
    }.to_json)

    presentation = described_class.from(page)

    expect(presentation.skeleton).to eq("auto")
    expect(presentation.eyebrow).to eq("Join the library")
    expect(presentation.title.length).to eq(120)
    expect(presentation.note).to eq("We never share your email.")
    expect(presentation.highlights.size).to eq(4)
    expect(presentation.highlights.map(&:icon)).to eq(%w[search check gift star])
    expect(presentation.highlights[1].body.length).to eq(160)
    expect(presentation.to_h["skeleton"]).to eq("auto")
    expect(presentation.to_h["highlights"].first).to include("icon" => "search", "title" => "Search")
  end

  it "treats a missing or malformed presentation as auto with empty copy" do
    expect(described_class.from_hash(nil).skeleton).to eq("auto")
    expect(described_class.from_hash("nope").highlights).to eq([])
    expect(described_class.from_hash({}).to_h).to eq("skeleton" => "auto")
  end

  it "keeps none, drops domain, and stores a well-formed page_skeleton key" do
    expect(described_class.from_hash("page_skeleton" => "none").page_skeleton).to eq("none")
    expect(described_class.from_hash("page_skeleton" => "domain").page_skeleton).to be_nil
    expect(described_class.from_hash("page_skeleton" => "glassmorphism").to_h["page_skeleton"]).to eq("glassmorphism")
    expect(described_class.from_hash("page_skeleton" => "Nope").page_skeleton).to be_nil
  end
end
