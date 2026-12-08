# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::Skin do
  include PageSkeletonsComponentHelpers

  it "reproduces today's public and member form cards when there is no style" do
    skin = described_class.default
    expect(skin.form_card_classes(:public)).to eq(
      "w-full rounded-2xl bg-white p-5 shadow-float ring-1 ring-slate-200/80 sm:p-8"
    )
    expect(skin.form_card_classes(:member)).to eq(
      "w-full rounded-2xl bg-white p-5 shadow-elevated ring-1 ring-neutral-900/[0.06] sm:p-7"
    )
    expect(skin.root_bg).to eq("bg-slate-50")
    expect(skin.chrome_text).to eq("text-slate-900")
    expect(skin.chrome_muted).to eq("text-slate-500")
    expect(skin.classic_card_classes).to eq("overflow-hidden rounded-2xl bg-white shadow-float ring-1 ring-slate-200/80")
    expect(skin.cover_card_classes).to eq(
      "relative w-full max-w-md rounded-2xl bg-white p-5 text-slate-900 shadow-float ring-1 ring-white/20 sm:p-8"
    )
    expect(skin.editorial_root).to eq("bg-stone-50 text-stone-900")
  end

  it "maps every surface to a complete card class string" do
    PageSkeletons::Tokens::OPTIONS.fetch("surface").each do |surface|
      skin = described_class.for(build_style(surface: surface))
      expect(skin.form_card_classes(:public)).to be_a(String)
      expect(skin.form_card_classes(:public)).to include("bg-")
      expect(skin.form_card_classes(:public)).not_to include("\#{")
    end
  end

  it "keeps a light form card on a dark backdrop" do
    skin = described_class.for(build_style(backdrop: "midnight", surface: "glass"))
    expect(skin.dark?).to eq(true)
    expect(skin.root_bg).to include("bg-slate-950")
    expect(skin.chrome_text).to eq("text-slate-100")
    expect(skin.form_card_classes(:public)).to include("bg-white/90")
  end

  it "resets the text colour on every light surface over a dark backdrop" do
    PageSkeletons::Tokens::OPTIONS.fetch("surface").each do |surface|
      skin = described_class.for(build_style(backdrop: "ink", surface: surface))
      expect(skin.form_card_classes(:public)).to include("text-slate-900")
    end
  end

  it "uses complete literal backdrop classes" do
    %w[plain tint gradient mesh aurora grid dots paper midnight ink].each do |backdrop|
      skin = described_class.for(build_style(backdrop: backdrop, accent: "indigo"))
      expect(skin.root_bg).to be_a(String)
      expect(skin.root_bg).not_to include("\#{")
    end
  end
end
