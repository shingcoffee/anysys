# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Contracts::Skeleton do
  def contract_for(attrs, skeleton: PageSkeleton.new)
    form = described_class.new(skeleton)
    form.validate(attrs)
    form
  end

  it "accepts a complete new skeleton" do
    form = contract_for({
      "key" => "frosted_glass",
      "name" => "Frosted",
      "description" => "A glass card.",
      "category" => "general",
      "frame" => "hero",
      "position" => 1,
      "archived" => false,
      "tokens" => PageSkeletons::Tokens::DEFAULTS
    })

    expect(form).to be_valid
  end

  it "rejects an invalid key, duplicate key and unknown token values" do
    create(:page_skeleton, key: "taken_style")

    expect(contract_for({ "key" => "Nope", "name" => "X", "category" => "general", "frame" => "auto",
                          "tokens" => {} }).errors[:key]).to include(I18n.t("page_skeletons.errors.key"))
    expect(contract_for({ "key" => "taken_style", "name" => "X", "category" => "general", "frame" => "auto",
                          "tokens" => {} }).errors[:key]).to include(I18n.t("page_skeletons.errors.key_taken"))
    expect(contract_for({ "key" => "ok_style", "name" => "X", "category" => "general", "frame" => "auto",
                          "tokens" => { "accent" => "neon" } }).errors[:tokens])
      .to include(I18n.t("page_skeletons.errors.tokens"))
  end
end
