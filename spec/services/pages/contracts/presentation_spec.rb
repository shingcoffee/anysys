# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pages::Contracts::Presentation do
  def validate(attrs)
    form = described_class.new(described_class::Input.new)
    form.validate(attrs)
    form
  end

  it "accepts a full presentation hash" do
    form = validate(
      "skeleton" => "spotlight",
      "eyebrow" => "Join the library",
      "title" => "Your library account",
      "subtitle" => "Open a membership in a minute.",
      "note" => "We never share your email.",
      "highlights" => [{ "icon" => "search", "title" => "Search", "body" => "Find books." }]
    )

    expect(form).to be_valid
  end

  it "rejects an unknown skeleton, overlong strings, too many highlights and an unknown icon" do
    form = validate(
      "skeleton" => "neon",
      "eyebrow" => "A" * 61,
      "title" => "B" * 121,
      "subtitle" => "C" * 281,
      "note" => "D" * 201,
      "highlights" => [
        { "icon" => "nope", "title" => "E" * 61, "body" => "F" * 161 },
        { "icon" => "check", "title" => "Two" },
        { "icon" => "check", "title" => "Three" },
        { "icon" => "check", "title" => "Four" },
        { "icon" => "check", "title" => "Five" }
      ]
    )

    expect(form).not_to be_valid
    expect(form.errors[:skeleton]).to include(I18n.t("page_skeletons.errors.skeleton"))
    expect(form.errors[:eyebrow]).to include(I18n.t("page_skeletons.errors.eyebrow"))
    expect(form.errors[:title]).to include(I18n.t("page_skeletons.errors.title"))
    expect(form.errors[:subtitle]).to include(I18n.t("page_skeletons.errors.subtitle"))
    expect(form.errors[:note]).to include(I18n.t("page_skeletons.errors.note"))
    expect(form.errors[:highlights]).to include(I18n.t("page_skeletons.errors.highlights"))
  end

  it "accepts auto and every catalog skeleton" do
    (PageSkeletons::KEYS + [PageSkeletons::AUTO]).each do |key|
      expect(validate("skeleton" => key)).to be_valid
    end
  end

  it "accepts none, domain, and any existing page style (archived included) and rejects an unknown one" do
    live = create(:page_skeleton, key: "live_style", name: "Live")
    create(:page_skeleton, key: "old_style", name: "Old", archived: true)

    expect(validate("page_skeleton" => "none")).to be_valid
    expect(validate("page_skeleton" => "domain")).to be_valid
    expect(validate("page_skeleton" => live.key)).to be_valid
    expect(validate("page_skeleton" => "old_style")).to be_valid
    expect(validate("page_skeleton" => "missing_style")).not_to be_valid
    expect(validate("page_skeleton" => "missing_style").errors[:page_skeleton])
      .to include(I18n.t("page_skeletons.errors.page_skeleton"))
  end
end
