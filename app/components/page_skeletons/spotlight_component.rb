# frozen_string_literal: true

module PageSkeletons
  class SpotlightComponent < BaseComponent
    def grid_classes
      if member_shell?
        "grid items-stretch gap-6 lg:grid-cols-12 lg:gap-8"
      elsif wide?
        "lg:grid lg:min-h-screen lg:grid-cols-12"
      else
        "lg:grid lg:min-h-screen lg:grid-cols-2"
      end
    end

    def brand_wrap_classes
      member_shell? || wide? ? "lg:col-span-5" : ""
    end

    def form_wrap_classes
      if member_shell?
        "lg:col-span-7"
      elsif wide?
        "relative flex min-h-full flex-col lg:col-span-7"
      else
        "relative flex min-h-full flex-col"
      end
    end

    def form_inner_classes
      if member_shell?
        "#{form_card_classes} flex h-full w-full min-w-0 flex-col"
      else
        "relative flex min-w-0 flex-1 items-center justify-center px-4 py-8 sm:px-8 lg:px-12 lg:py-8"
      end
    end

    def form_surface_classes
      member_shell? ? "" : "#{form_card_classes} #{form_width_class}"
    end
  end
end
