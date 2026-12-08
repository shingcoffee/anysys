# frozen_string_literal: true

module PageSkeletons
  # Literal Tailwind class strings for a visual Style (or today's defaults).
  # Tailwind cannot see interpolated fragments, so every utility here is a
  # complete class name. Skin.default reproduces the pre-style class strings.
  class Skin
    DEFAULT_FORM_CARD = {
      public: "w-full rounded-2xl bg-white p-5 shadow-float ring-1 ring-slate-200/80 sm:p-8",
      member: "w-full rounded-2xl bg-white p-5 shadow-elevated ring-1 ring-neutral-900/[0.06] sm:p-7"
    }.freeze

    DEFAULT_CLASSIC_CARD = "overflow-hidden rounded-2xl bg-white shadow-float ring-1 ring-slate-200/80"
    DEFAULT_COVER_CARD = "relative w-full max-w-md rounded-2xl bg-white p-5 text-slate-900 shadow-float ring-1 ring-white/20 sm:p-8"
    DEFAULT_MINIMAL_PUBLIC = "w-full min-w-0 rounded-2xl bg-white/80 p-5 ring-1 ring-slate-200/80 sm:p-6"
    DEFAULT_CANVAS_PUBLIC = "w-full min-w-0 rounded-2xl bg-white p-6 shadow-float ring-1 ring-slate-200/80 sm:p-8 lg:p-10"
    DEFAULT_CANVAS_MEMBER = "w-full min-w-0 rounded-2xl bg-white p-6 shadow-elevated ring-1 ring-neutral-900/[0.06] sm:p-8 lg:p-10"
    DEFAULT_EDITORIAL_ROOT = "bg-stone-50 text-stone-900"

    ROOT_BG = {
      "plain" => "bg-slate-50",
      "paper" => "bg-amber-50",
      "midnight" => "bg-slate-950",
      "ink" => "bg-zinc-950",
      "grid" => "bg-slate-50 bg-[linear-gradient(to_right,rgb(15_23_42/0.06)_1px,transparent_1px),linear-gradient(to_bottom,rgb(15_23_42/0.06)_1px,transparent_1px)] bg-[size:24px_24px]",
      "dots" => "bg-slate-50 bg-[radial-gradient(rgb(15_23_42/0.12)_1px,transparent_1px)] bg-[size:16px_16px]"
    }.freeze

    TINT_BG = {
      "indigo" => "bg-indigo-50",
      "blue" => "bg-blue-50",
      "emerald" => "bg-emerald-50",
      "rose" => "bg-rose-50",
      "amber" => "bg-amber-50",
      "violet" => "bg-violet-50",
      "teal" => "bg-teal-50",
      "slate" => "bg-slate-100"
    }.freeze

    GRADIENT_BG = {
      "indigo" => "bg-gradient-to-br from-indigo-50 via-white to-violet-50",
      "blue" => "bg-gradient-to-br from-blue-50 via-white to-sky-50",
      "emerald" => "bg-gradient-to-br from-emerald-50 via-white to-teal-50",
      "rose" => "bg-gradient-to-br from-rose-50 via-white to-pink-50",
      "amber" => "bg-gradient-to-br from-amber-50 via-white to-orange-50",
      "violet" => "bg-gradient-to-br from-violet-50 via-white to-purple-50",
      "teal" => "bg-gradient-to-br from-teal-50 via-white to-cyan-50",
      "slate" => "bg-gradient-to-br from-slate-100 via-white to-zinc-50"
    }.freeze

    MESH_BG = {
      "indigo" => "bg-indigo-50 bg-[radial-gradient(at_20%_20%,rgb(199_210_254/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(221_214_254/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(224_231_255/0.9),transparent_50%)]",
      "blue" => "bg-blue-50 bg-[radial-gradient(at_20%_20%,rgb(191_219_254/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(186_230_253/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(219_234_254/0.9),transparent_50%)]",
      "emerald" => "bg-emerald-50 bg-[radial-gradient(at_20%_20%,rgb(167_243_208/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(153_246_228/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(209_250_229/0.9),transparent_50%)]",
      "rose" => "bg-rose-50 bg-[radial-gradient(at_20%_20%,rgb(254_205_211/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(251_207_232/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(255_228_230/0.9),transparent_50%)]",
      "amber" => "bg-amber-50 bg-[radial-gradient(at_20%_20%,rgb(253_230_138/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(254_215_170/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(254_243_199/0.9),transparent_50%)]",
      "violet" => "bg-violet-50 bg-[radial-gradient(at_20%_20%,rgb(221_214_254/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(233_213_255/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(237_233_254/0.9),transparent_50%)]",
      "teal" => "bg-teal-50 bg-[radial-gradient(at_20%_20%,rgb(153_246_228/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(165_243_252/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(204_251_241/0.9),transparent_50%)]",
      "slate" => "bg-slate-100 bg-[radial-gradient(at_20%_20%,rgb(226_232_240/0.9),transparent_50%),radial-gradient(at_80%_0%,rgb(228_228_231/0.8),transparent_45%),radial-gradient(at_80%_80%,rgb(241_245_249/0.9),transparent_50%)]"
    }.freeze

    AURORA_BG = {
      "indigo" => "bg-gradient-to-br from-indigo-100 via-violet-50 to-slate-50",
      "blue" => "bg-gradient-to-br from-blue-100 via-sky-50 to-slate-50",
      "emerald" => "bg-gradient-to-br from-emerald-100 via-teal-50 to-slate-50",
      "rose" => "bg-gradient-to-br from-rose-100 via-pink-50 to-slate-50",
      "amber" => "bg-gradient-to-br from-amber-100 via-orange-50 to-slate-50",
      "violet" => "bg-gradient-to-br from-violet-100 via-purple-50 to-slate-50",
      "teal" => "bg-gradient-to-br from-teal-100 via-cyan-50 to-slate-50",
      "slate" => "bg-gradient-to-br from-slate-200 via-zinc-50 to-slate-50"
    }.freeze

    CORNERS = {
      "sharp" => "rounded-none",
      "soft" => "rounded-lg",
      "round" => "rounded-2xl",
      "pill" => "rounded-3xl"
    }.freeze

    HEADING_FONT = {
      "sans" => "font-sans",
      "geometric" => "font-sans",
      "grotesk" => "font-sans",
      "serif" => "font-serif",
      "display" => "font-serif",
      "elegant" => "font-serif",
      "technical" => "font-mono",
      "mono" => "font-mono",
      "expressive" => "font-sans"
    }.freeze

    DENSITY_PAD_PUBLIC = {
      "compact" => "p-4 sm:p-5",
      "regular" => "p-5 sm:p-8",
      "spacious" => "p-6 sm:p-10"
    }.freeze

    DENSITY_PAD_MEMBER = {
      "compact" => "p-4 sm:p-5",
      "regular" => "p-5 sm:p-7",
      "spacious" => "p-6 sm:p-9"
    }.freeze

    DENSITY_STACK = {
      "compact" => "space-y-4",
      "regular" => "space-y-5",
      "spacious" => "space-y-8"
    }.freeze

    SURFACE_LIGHT = {
      "elevated" => "bg-white shadow-float ring-1 ring-slate-200/80",
      "flat" => "bg-white ring-1 ring-slate-200",
      "outline" => "bg-white ring-2 ring-slate-300",
      "glass" => "bg-white/80 backdrop-blur-md shadow-float ring-1 ring-white/50",
      "clay" => "bg-stone-50 shadow-sm ring-1 ring-stone-200",
      "soft" => "bg-white shadow-sm ring-1 ring-slate-100",
      "brutal" => "bg-white ring-2 ring-slate-900",
      "paper" => "bg-amber-50/80 shadow-sm ring-1 ring-amber-100",
      "inset" => "bg-slate-50 shadow-inner ring-1 ring-inset ring-slate-200"
    }.freeze

    # Light cards on a dark backdrop reset the text colour; otherwise fields
    # inherit the light chrome text and disappear on the white surface.
    SURFACE_ON_DARK = {
      "elevated" => "bg-white text-slate-900 shadow-float ring-1 ring-white/20",
      "flat" => "bg-white text-slate-900 ring-1 ring-white/25",
      "outline" => "bg-white text-slate-900 ring-2 ring-white/40",
      "glass" => "bg-white/90 text-slate-900 backdrop-blur-md shadow-float ring-1 ring-white/40",
      "clay" => "bg-white text-slate-900 shadow-sm ring-1 ring-white/20",
      "soft" => "bg-white text-slate-900 shadow-sm ring-1 ring-white/20",
      "brutal" => "bg-white text-slate-900 ring-2 ring-white",
      "paper" => "bg-white text-slate-900 shadow-sm ring-1 ring-white/20",
      "inset" => "bg-white text-slate-900 shadow-inner ring-1 ring-inset ring-slate-200"
    }.freeze

    SURFACE_MEMBER = {
      "elevated" => "bg-white shadow-elevated ring-1 ring-neutral-900/[0.06]",
      "flat" => "bg-white ring-1 ring-neutral-900/[0.06]",
      "outline" => "bg-white ring-2 ring-neutral-300",
      "glass" => "bg-white/80 backdrop-blur-md shadow-elevated ring-1 ring-neutral-900/[0.06]",
      "clay" => "bg-stone-50 shadow-sm ring-1 ring-stone-200",
      "soft" => "bg-white shadow-sm ring-1 ring-neutral-900/[0.04]",
      "brutal" => "bg-white ring-2 ring-neutral-900",
      "paper" => "bg-amber-50/80 shadow-sm ring-1 ring-amber-100",
      "inset" => "bg-neutral-50 shadow-inner ring-1 ring-inset ring-neutral-200"
    }.freeze

    ACCENT_BAR = {
      "indigo" => "bg-indigo-500",
      "blue" => "bg-blue-500",
      "emerald" => "bg-emerald-500",
      "rose" => "bg-rose-500",
      "amber" => "bg-amber-500",
      "violet" => "bg-violet-500",
      "teal" => "bg-teal-500",
      "slate" => "bg-slate-500"
    }.freeze

    DARK_BACKDROPS = %w[midnight ink].freeze

    def self.default
      @default ||= new(nil)
    end

    def self.for(style)
      style.nil? ? default : new(style)
    end

    def initialize(style)
      @style = style
    end

    attr_reader :style

    def styled?
      !style.nil?
    end

    def dark?
      return false unless styled?

      if style.respond_to?(:dark?)
        style.dark?
      else
        DARK_BACKDROPS.include?(backdrop)
      end
    end

    def hue
      raw = if style.respond_to?(:hue)
        style.hue
      else
        token("accent")
      end
      Palette::HUES.key?(raw.to_s) ? raw.to_s : "indigo"
    end

    def backdrop
      raw = style.respond_to?(:backdrop) ? style.backdrop : token("backdrop")
      raw.to_s.presence || "plain"
    end

    def surface
      raw = style.respond_to?(:surface) ? style.surface : token("surface")
      raw.to_s.presence || "elevated"
    end

    def density
      raw = style.respond_to?(:density) ? style.density : token("density")
      raw.to_s.presence || "regular"
    end

    def corners
      token("corners").presence || "round"
    end

    def type_key
      token("type").presence || "sans"
    end

    def root_bg
      return "bg-slate-50" unless styled?

      case backdrop
      when "tint" then TINT_BG.fetch(hue, TINT_BG["indigo"])
      when "gradient" then GRADIENT_BG.fetch(hue, GRADIENT_BG["indigo"])
      when "mesh" then MESH_BG.fetch(hue, MESH_BG["indigo"])
      when "aurora" then AURORA_BG.fetch(hue, AURORA_BG["indigo"])
      else ROOT_BG.fetch(backdrop, ROOT_BG["plain"])
      end
    end

    def chrome_text
      styled? && dark? ? "text-slate-100" : "text-slate-900"
    end

    def chrome_muted
      styled? && dark? ? "text-slate-300" : "text-slate-500"
    end

    def editorial_root
      return DEFAULT_EDITORIAL_ROOT unless styled?

      "#{root_bg} #{chrome_text}"
    end

    def editorial_chrome_text
      styled? ? chrome_text : "text-stone-900"
    end

    def editorial_chrome_muted
      styled? ? chrome_muted : "text-stone-500"
    end

    def editorial_body_text
      styled? ? chrome_text : "text-stone-800"
    end

    def heading_font_class
      return "" unless styled?

      HEADING_FONT.fetch(type_key, HEADING_FONT["sans"])
    end

    def form_card_classes(shell)
      shell = shell.to_sym
      return DEFAULT_FORM_CARD.fetch(shell, DEFAULT_FORM_CARD[:public]) unless styled?

      pad = shell == :member ? DENSITY_PAD_MEMBER.fetch(density, DENSITY_PAD_MEMBER["regular"]) : DENSITY_PAD_PUBLIC.fetch(density, DENSITY_PAD_PUBLIC["regular"])
      ["w-full min-w-0 @container", corners_class, surface_classes(shell), pad].join(" ")
    end

    def classic_card_classes
      return DEFAULT_CLASSIC_CARD unless styled?

      ["overflow-hidden min-w-0 @container", corners_class, surface_classes(:public)].join(" ")
    end

    def cover_card_classes
      return DEFAULT_COVER_CARD unless styled?

      pad = DENSITY_PAD_PUBLIC.fetch(density, DENSITY_PAD_PUBLIC["regular"])
      ["relative w-full max-w-md min-w-0 @container text-slate-900", corners_class, surface_classes(:public), pad].join(" ")
    end

    def minimal_surface_classes(shell)
      return (shell.to_sym == :member ? DEFAULT_FORM_CARD[:member] : DEFAULT_MINIMAL_PUBLIC) unless styled?

      form_card_classes(shell)
    end

    def canvas_card_classes(shell)
      unless styled?
        return shell.to_sym == :member ? DEFAULT_CANVAS_MEMBER : DEFAULT_CANVAS_PUBLIC
      end

      form_card_classes(shell)
    end

    def density_stack
      return "space-y-5" unless styled?

      DENSITY_STACK.fetch(density, DENSITY_STACK["regular"])
    end

    def form_body_classes
      "min-w-0 @container"
    end

    def brand_panel_extra
      dark? ? "ring-1 ring-white/10" : ""
    end

    def accent_bar
      ACCENT_BAR.fetch(hue, ACCENT_BAR["indigo"])
    end

    def swatch_card
      return "rounded-xl bg-white shadow-float ring-1 ring-slate-200/80" unless styled?

      [corners_class, surface_classes(:public)].join(" ")
    end

    private

    def token(name)
      return "" unless style

      tokens = if style.respond_to?(:tokens)
        style.tokens
      else
        {}
      end
      hash = tokens.is_a?(Hash) ? tokens.stringify_keys : {}
      hash[name.to_s].to_s
    end

    def corners_class
      key = corners
      key = "sharp" if surface == "brutal" && key == "round"
      CORNERS.fetch(key, CORNERS["round"])
    end

    def surface_classes(shell)
      if shell.to_sym == :member && !dark?
        SURFACE_MEMBER.fetch(surface, SURFACE_MEMBER["elevated"])
      elsif dark?
        SURFACE_ON_DARK.fetch(surface, SURFACE_ON_DARK["elevated"])
      else
        SURFACE_LIGHT.fetch(surface, SURFACE_LIGHT["elevated"])
      end
    end
  end
end
