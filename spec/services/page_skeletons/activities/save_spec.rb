# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Activities::Save do
  def save(skeleton, **params)
    described_class.call(skeleton: skeleton, params: params.stringify_keys)
  end

  it "creates a skeleton, normalizes tokens, and ignores junk token keys" do
    skeleton = PageSkeleton.new
    result = save(skeleton, key: "frosted_glass", name: " Frosted ",
                            description: "A glass card.", category: "landing", frame: "hero",
                            tokens: { "accent" => "teal", "nope" => "x", "corners" => "round" })

    expect(result).to be_success
    expect(skeleton.reload).to have_attributes(key: "frosted_glass", name: "Frosted", category: "landing", frame: "hero")
    expect(skeleton.tokens["accent"]).to eq("teal")
    expect(skeleton.tokens["corners"]).to eq("round")
    expect(skeleton.tokens).not_to have_key("nope")
    expect(skeleton.tokens.keys).to match_array(PageSkeletons::Tokens::TOKENS)
  end

  it "rejects a reserved key, unknown category, unknown frame and overlong name" do
    expect(save(PageSkeleton.new, key: "none", name: "X").errors[:key])
      .to include(I18n.t("page_skeletons.errors.reserved_key"))
    expect(save(PageSkeleton.new, key: "ok_style", name: "X", category: "web").errors[:category])
      .to include(I18n.t("page_skeletons.errors.category"))
    expect(save(PageSkeleton.new, key: "ok_style", name: "X", frame: "neon").errors[:frame])
      .to include(I18n.t("page_skeletons.errors.frame"))
    expect(save(PageSkeleton.new, key: "ok_style", name: "A" * 81).errors[:name])
      .to include(I18n.t("page_skeletons.errors.name"))
  end

  it "reports non-Hash tokens as invalid instead of raising" do
    [[], "glass", [%w[accent teal]]].each do |tokens|
      result = save(PageSkeleton.new, key: "odd_tokens", name: "Odd", tokens: tokens)

      expect(result).not_to be_success
      expect(result.errors[:tokens]).to include(I18n.t("page_skeletons.errors.tokens"))
    end
    expect(PageSkeleton.exists?(key: "odd_tokens")).to be(false)
  end

  it "does not change the key on update" do
    skeleton = create(:page_skeleton, key: "keep_me", name: "Keep")
    result = save(skeleton, key: "other_key", name: "Renamed")

    expect(result).to be_success
    expect(skeleton.reload).to have_attributes(key: "keep_me", name: "Renamed")
  end
end
