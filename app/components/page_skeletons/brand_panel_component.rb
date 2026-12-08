# frozen_string_literal: true

module PageSkeletons
  class BrandPanelComponent < ApplicationComponent
    def initialize(layout:, palette:, brand_name: nil, shell: :public, locale: false, sticky: false, skin: nil)
      @layout = layout
      @palette = palette
      @brand_name = brand_name
      @shell = shell.to_sym
      @locale = locale
      @sticky = sticky
      @skin = skin || Skin.default
    end

    attr_reader :layout, :palette, :brand_name, :skin

    def public_shell?
      @shell == :public
    end

    def member_shell?
      @shell == :member
    end

    def locale?
      @locale
    end

    def sticky?
      @sticky
    end

    def brand_initial
      brand_name.to_s.strip[0]&.upcase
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
        item_title, icon, body =
          if item.respond_to?(:title)
            [item.title, item.icon, item.body]
          elsif item.is_a?(Hash)
            [item[:title] || item["title"], item[:icon] || item["icon"], item[:body] || item["body"]]
          end
        next if item_title.blank?

        { icon: icon.presence || "check", title: item_title, body: body.to_s.presence }
      end
    end

    def pattern_id
      "page-skeleton-dots-#{object_id}"
    end

    def show_summary?
      highlights.empty?
    end

    def aside_classes
      extra = skin.brand_panel_extra
      if member_shell?
        "relative isolate flex h-full min-w-0 overflow-hidden rounded-2xl p-6 text-white shadow-lg sm:p-8 #{palette.brand_panel} #{extra}".squish
      elsif sticky?
        "relative isolate min-w-0 overflow-hidden px-6 pb-10 pt-6 text-white sm:px-10 sm:pb-12 sm:pt-8 lg:sticky lg:top-0 lg:flex lg:h-screen lg:flex-col lg:justify-between lg:px-14 lg:py-10 xl:px-16 #{palette.brand_panel} #{extra}".squish
      else
        "relative isolate min-w-0 overflow-hidden px-6 pb-10 pt-6 text-white sm:px-10 sm:pb-12 sm:pt-8 lg:flex lg:flex-col lg:justify-between lg:px-14 lg:py-10 xl:px-16 #{palette.brand_panel} #{extra}".squish
      end
    end
  end
end
