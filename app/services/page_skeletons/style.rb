# frozen_string_literal: true

module PageSkeletons
  Style = Data.define(:key, :name, :frame, :tokens) do
    DARK_BACKDROPS = %w[midnight ink].freeze
    FIELD_FONT = {
      "sans" => "sans",
      "geometric" => "sans",
      "grotesk" => "sans",
      "serif" => "serif",
      "display" => "serif",
      "elegant" => "serif",
      "technical" => "sans",
      "mono" => "mono",
      "expressive" => "sans"
    }.freeze
    PAIRINGS = {
      "sans" => { heading: "inter", body: "inter" },
      "geometric" => { heading: "outfit", body: "dm_sans" },
      "grotesk" => { heading: "space_grotesk", body: "inter" },
      "serif" => { heading: "newsreader", body: "newsreader" },
      "display" => { heading: "fraunces", body: "inter" },
      "elegant" => { heading: "cormorant", body: "jost" },
      "technical" => { heading: "plex_sans", body: "plex_sans" },
      "mono" => { heading: "plex_mono", body: "plex_mono" },
      "expressive" => { heading: "bricolage", body: "dm_sans" }
    }.freeze
    MONO_FAMILY = "plex_mono"
    SANS_FAMILIES = %w[inter space_grotesk dm_sans outfit jost instrument_sans plex_sans bricolage source_sans].freeze
    SERIF_FAMILIES = %w[newsreader fraunces playfair cormorant instrument_serif].freeze
    CORNER_RADIUS = { "sharp" => "sm", "soft" => "lg", "round" => "lg", "pill" => "full" }.freeze
    DENSITY_SPACING = { "compact" => "tight", "regular" => "normal", "spacious" => "relaxed" }.freeze
    DENSITY_SIZE = { "compact" => "sm", "regular" => "md", "spacious" => "lg" }.freeze
    DENSITY_PADDING = { "compact" => "compact", "regular" => "normal", "spacious" => "spacious" }.freeze
    SURFACE_SHADOW = {
      "elevated" => "lg", "flat" => "none", "outline" => "none", "glass" => "lg", "clay" => "md",
      "soft" => "sm", "brutal" => "none", "paper" => "sm", "inset" => "none"
    }.freeze
    SURFACE_BORDER = {
      "elevated" => "none", "flat" => "none", "outline" => "visible", "glass" => "subtle", "clay" => "none",
      "soft" => "none", "brutal" => "strong", "paper" => "subtle", "inset" => "subtle"
    }.freeze
    SURFACE_BACKGROUND = {
      "elevated" => "white", "flat" => "white", "outline" => "white", "glass" => "white", "clay" => "warm",
      "soft" => "gray", "brutal" => "white", "paper" => "warm", "inset" => "gray"
    }.freeze
    RADII = {
      "sharp" => Websites::Theme::RADII.fetch("sharp"),
      "soft" => Websites::Theme::RADII.fetch("soft"),
      "round" => {
        "--radius-sm" => "0.625rem", "--radius-md" => "0.875rem", "--radius-lg" => "1.25rem",
        "--radius-xl" => "1.5rem", "--radius-2xl" => "2rem", "--radius-3xl" => "2.75rem"
      },
      # Fields turn pill-shaped through the theme's border_radius "full"; these
      # variables also round cards and panels, so they stay finite.
      "pill" => {
        "--radius-sm" => "0.75rem", "--radius-md" => "1rem", "--radius-lg" => "1.5rem",
        "--radius-xl" => "1.75rem", "--radius-2xl" => "2.25rem", "--radius-3xl" => "3rem"
      }
    }.freeze

    def self.from(record)
      new(
        key: record.key.to_s,
        name: record.name.to_s,
        frame: record.frame_key,
        tokens: Tokens.normalize(record.tokens)
      )
    end

    def hue = tokens["accent"]
    def backdrop = tokens["backdrop"]
    def surface = tokens["surface"]
    def density = tokens["density"]
    def dark? = DARK_BACKDROPS.include?(backdrop)

    def theme
      {
        "primary_color" => hue,
        "accent_color" => hue,
        "font_family" => FIELD_FONT.fetch(tokens["type"]),
        "border_radius" => CORNER_RADIUS.fetch(tokens["corners"]),
        "input_style" => tokens["inputs"],
        "form_background" => dark? ? "gray" : SURFACE_BACKGROUND.fetch(surface),
        "form_width" => "xl",
        "form_shadow" => SURFACE_SHADOW.fetch(surface),
        "form_padding" => DENSITY_PADDING.fetch(density),
        "form_border" => SURFACE_BORDER.fetch(surface),
        "field_spacing" => DENSITY_SPACING.fetch(density),
        "input_size" => DENSITY_SIZE.fetch(density),
        "label_style" => tokens["labels"],
        "button_style" => tokens["buttons"],
        "button_width" => "full",
        "button_size" => DENSITY_SIZE.fetch(density)
      }
    end

    def root_style
      vars = {
        "--font-sans" => Websites::Fonts.stack(sans_family),
        "--font-serif" => Websites::Fonts.stack(serif_family),
        "--font-mono" => Websites::Fonts.stack(MONO_FAMILY)
      }
      vars.merge!(RADII.fetch(tokens["corners"]))
      Websites::Theme::NEUTRAL_RAMPS.fetch(tokens["neutral"]).each do |shade, value|
        vars["--color-slate-#{shade}"] = value
        vars["--color-gray-#{shade}"] = value
      end
      vars.map { |name, value| "#{name}: #{value};" }.join(" ")
    end

    def font_keys
      [pairing.fetch(:heading), pairing.fetch(:body), MONO_FAMILY].uniq
    end

    def font_stylesheet_url
      Websites::Fonts.stylesheet_url(font_keys)
    end

    private

    def pairing
      PAIRINGS.fetch(tokens["type"])
    end

    def sans_family
      family = pairing.fetch(:body)
      SANS_FAMILIES.include?(family) ? family : "inter"
    end

    def serif_family
      family = pairing.fetch(:heading)
      SERIF_FAMILIES.include?(family) ? family : "newsreader"
    end
  end
end
