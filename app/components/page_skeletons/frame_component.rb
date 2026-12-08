# frozen_string_literal: true

module PageSkeletons
  class FrameComponent < ApplicationComponent
    include ThemeResolver

    SKELETONS = {
      "spotlight" => SpotlightComponent,
      "stepper" => StepperComponent,
      "classic" => ClassicComponent,
      "editorial" => EditorialComponent,
      "document" => DocumentComponent,
      "minimal" => MinimalComponent,
      "cover" => CoverComponent,
      "hero" => HeroComponent,
      "sidebar" => SidebarComponent,
      "sections" => SectionsComponent,
      "canvas" => CanvasComponent
    }.freeze

    def initialize(layout:, page:, shell:, brand_name: nil, notice: nil, alert: nil,
                   success_message: nil, restart_url: nil, journey: nil, journey_step: nil, values: {})
      @layout = layout
      @page = page
      @shell = shell.to_sym
      @brand_name = brand_name
      @notice = notice
      @alert = alert
      @success_message = success_message
      @restart_url = restart_url
      @journey = journey
      @journey_step = journey_step
      @values = values || {}
    end

    attr_reader :layout, :page, :shell, :brand_name, :notice, :alert,
                :success_message, :restart_url, :journey, :journey_step, :values

    def public_shell?
      shell == :public
    end

    def member_shell?
      shell == :member
    end

    def split?
      layout.key.to_s == "spotlight"
    end

    def full_bleed?
      %w[spotlight cover].include?(layout.key.to_s)
    end

    def palette
      @palette ||= Palette.for(hue)
    end

    def skin
      @skin ||= Skin.for(layout_style)
    end

    def font_class
      if layout_style
        skin.heading_font_class.presence || resolve_font_class(theme_hash)
      else
        resolve_font_class(theme_hash)
      end
    end

    def hue
      raw = if layout_style.respond_to?(:hue)
        layout_style.hue.to_s
      else
        theme_hash["primary_color"].to_s
      end
      Palette::HUES.key?(raw) ? raw : "indigo"
    end

    def brand_initial
      brand_name.to_s.strip[0]&.upcase
    end

    def skeleton_class
      SKELETONS.fetch(layout.key.to_s, ClassicComponent)
    end

    def skeleton_args
      {
        layout: layout,
        palette: palette,
        font_class: font_class,
        shell: shell,
        brand_name: brand_name,
        success_message: success_message,
        restart_url: restart_url,
        journey: journey,
        journey_step: journey_step,
        values: values,
        skin: skin
      }
    end

    def public_root_classes
      bg = skin.root_bg
      text = skin.chrome_text
      if full_bleed?
        "min-h-screen #{bg} #{text} antialiased #{font_class}".squish
      else
        "relative isolate min-h-screen overflow-x-clip #{bg} #{text} antialiased #{font_class}".squish
      end
    end

    def layout_style = layout.style

    def style_key = layout_style&.key.presence

    def root_style_attr = layout_style&.root_style.presence

    def font_stylesheet_url = layout_style&.font_stylesheet_url.presence

    def locale_switcher_inverted?
      skin.dark?
    end

    private

    def theme_hash
      layout_theme = layout.theme
      if layout_theme.present?
        hash = layout_theme
        return hash.is_a?(Hash) ? hash.stringify_keys : {}
      end

      config = page.respond_to?(:configuration_json) ? page.configuration_json : {}
      hash = config.is_a?(Hash) ? config : {}
      theme = hash["theme"] || hash[:theme] || {}
      theme.is_a?(Hash) ? theme.stringify_keys : {}
    end
  end
end
