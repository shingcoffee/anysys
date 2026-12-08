# frozen_string_literal: true

module PageSkeletons
  # Shared assigns and copy helpers for every skeleton surface.
  class BaseComponent < ApplicationComponent
    FORM_WIDTH_NARROW = "max-w-md"
    FORM_WIDTH_REGULAR = "max-w-xl"
    FORM_WIDTH_WIDE = "max-w-3xl"

    def initialize(layout:, palette:, font_class:, shell:, brand_name: nil,
                   success_message: nil, restart_url: nil, journey: nil, journey_step: nil,
                   values: {}, notice: nil, alert: nil, skin: nil)
      @layout = layout
      @palette = palette
      @font_class = font_class
      @shell = shell.to_sym
      @brand_name = brand_name
      @success_message = success_message
      @restart_url = restart_url
      @journey = journey
      @journey_step = journey_step
      @values = values || {}
      @notice = notice
      @alert = alert
      @skin = skin || Skin.default
    end

    attr_reader :layout, :palette, :font_class, :shell, :brand_name,
                :success_message, :restart_url, :journey, :journey_step, :values,
                :notice, :alert, :skin

    def public_shell?
      shell == :public
    end

    def member_shell?
      shell == :member
    end

    def success?
      success_message.present?
    end

    def wide?
      layout.form_width.to_s == "wide"
    end

    def form_width_class
      case layout.form_width.to_s
      when "narrow" then FORM_WIDTH_NARROW
      when "wide" then FORM_WIDTH_WIDE
      else FORM_WIDTH_REGULAR
      end
    end

    def eyebrow
      layout.eyebrow.to_s.presence
    end

    def title
      layout.title.to_s
    end

    def subtitle
      layout.subtitle.to_s.presence
    end

    def note
      layout.presentation&.note.to_s.presence
    end

    def intro_items
      Array(layout.intro).filter_map do |item|
        type, text =
          if item.respond_to?(:type)
            [item.type, item.text]
          elsif item.is_a?(Hash)
            [item[:type] || item["type"], item[:text] || item["text"]]
          end
        next if text.blank?

        [type.to_s, text]
      end
    end

    def highlights
      Array(layout.presentation&.highlights).filter_map do |item|
        title, icon, body =
          if item.respond_to?(:title)
            [item.title, item.icon, item.body]
          elsif item.is_a?(Hash)
            [item[:title] || item["title"], item[:icon] || item["icon"], item[:body] || item["body"]]
          end
        next if title.blank?

        { icon: icon.presence || "check", title: title, body: body.to_s.presence }
      end
    end

    def brand_initial
      brand_name.to_s.strip[0]&.upcase
    end

    def profile_sections
      profile = layout.profile
      return [] unless profile.respond_to?(:sections)

      Array(profile.sections).filter_map do |item|
        anchor, section_title =
          if item.respond_to?(:anchor)
            [item.anchor, item.title]
          elsif item.is_a?(Hash)
            [item[:anchor] || item["anchor"], item[:title] || item["title"]]
          end
        next if anchor.blank? || section_title.blank?

        { anchor: anchor.to_s, title: section_title.to_s }
      end
    end

    def show_section_index?
      profile_sections.size >= 2
    end

    def form_card_classes
      skin.form_card_classes(shell)
    end

    def form_body_classes
      skin.form_body_classes
    end

    def chrome_text
      skin.chrome_text
    end

    def chrome_muted
      skin.chrome_muted
    end

    # Public chrome painted straight onto a dark backdrop (not inside a card).
    def dark_chrome?
      public_shell? && skin.dark?
    end

    def title_classes
      "min-w-0 break-words [overflow-wrap:anywhere]"
    end
  end
end
