# frozen_string_literal: true

module PageSkeletons
  class HeroComponent < BaseComponent
    def band_classes
      extra = skin.brand_panel_extra
      if member_shell?
        "relative isolate overflow-hidden rounded-2xl px-5 pb-20 pt-8 text-white sm:px-8 sm:pb-24 sm:pt-10 #{palette.hero_band} #{extra}".squish
      else
        "relative isolate overflow-hidden px-4 pb-24 pt-10 text-white sm:px-6 sm:pb-28 sm:pt-14 lg:px-8 #{palette.hero_band} #{extra}".squish
      end
    end

    def form_wrap_classes
      if member_shell?
        "relative mx-auto w-full min-w-0 -mt-16 sm:-mt-24 #{form_width_class}"
      else
        "relative mx-auto w-full min-w-0 -mt-16 px-4 sm:-mt-24 sm:px-6 #{form_width_class}"
      end
    end
  end
end
