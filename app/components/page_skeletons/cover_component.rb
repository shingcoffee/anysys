# frozen_string_literal: true

module PageSkeletons
  class CoverComponent < BaseComponent
    def aurora_classes
      extra = skin.brand_panel_extra
      if member_shell?
        "relative isolate overflow-hidden rounded-2xl px-4 py-8 text-white sm:px-8 sm:py-10 #{palette.brand_panel} #{extra}".squish
      else
        "relative isolate flex min-h-screen flex-col overflow-hidden px-4 py-8 text-white sm:px-6 sm:py-10 #{palette.brand_panel} #{extra}".squish
      end
    end

    def card_classes
      skin.cover_card_classes
    end

    def pattern_id
      "page-skeleton-cover-dots-#{object_id}"
    end
  end
end
