# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Tokens do
  it "drops unknown keys and values and fills defaults" do
    tokens = described_class.normalize("accent" => "rose", "nope" => "x", "corners" => "hexagon", "density" => "spacious")

    expect(tokens).to eq(
      described_class::DEFAULTS.merge("accent" => "rose", "density" => "spacious")
    )
    expect(tokens.keys).to match_array(described_class::TOKENS)
  end
end

RSpec.describe PageSkeletons::Style do
  def style_for(tokens = {}, frame: "auto")
    record = PageSkeleton.new(key: "demo", name: "Demo", frame: frame, tokens: tokens)
    described_class.from(record)
  end

  it "maps tokens onto a complete field theme" do
    style = style_for({
      "accent" => "teal", "corners" => "pill", "type" => "serif", "backdrop" => "ink",
      "surface" => "brutal", "density" => "compact", "inputs" => "underline",
      "labels" => "uppercase", "buttons" => "gradient"
    })

    expect(style.hue).to eq("teal")
    expect(style.dark?).to be(true)
    expect(style.theme).to include(
      "primary_color" => "teal",
      "accent_color" => "teal",
      "font_family" => "serif",
      "border_radius" => "full",
      "input_style" => "underline",
      "label_style" => "uppercase",
      "button_style" => "gradient",
      "field_spacing" => "tight",
      "input_size" => "sm",
      "button_size" => "sm",
      "form_padding" => "compact",
      "form_shadow" => "none",
      "form_border" => "strong"
    )
    expect(style.theme.keys).to match_array(%w[
      primary_color accent_color font_family border_radius input_style form_background
      form_width form_shadow form_padding form_border field_spacing input_size
      label_style button_style button_width button_size
    ])
  end

  it "builds root_style only from constant tables" do
    style = style_for({ "type" => "elegant", "corners" => "round", "neutral" => "warm" })
    css = style.root_style

    expect(css).to include("--font-sans:")
    expect(css).to include("--font-serif:")
    expect(css).to include("--font-mono:")
    expect(css).to include("--radius-lg:")
    expect(css).to include("--color-slate-50:")
    expect(css).to include("--color-gray-50:")
    expect(css).to include(Websites::Fonts.stack("cormorant"))
    expect(css).to include(Websites::Theme::NEUTRAL_RAMPS.fetch("warm").fetch("50"))
    expect(style.font_stylesheet_url).to include("fonts.bunny.net")
    expect(style.font_keys).to include("cormorant", "jost", "plex_mono")
  end
end
