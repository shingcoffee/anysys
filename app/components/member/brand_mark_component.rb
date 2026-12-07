# frozen_string_literal: true

module Member
  # The app icon as a tile — the violet Sapphire gem on the deep-purple
  # rounded square of /icon.svg — for the member sidebar, the mobile top bar
  # and the /auth/* pages. Decorative: the customer name beside it is the label.
  class BrandMarkComponent < ApplicationComponent
    SIZES = {
      sm: { tile: "size-7 rounded-lg", logo: "h-4" },
      md: { tile: "size-8 rounded-lg", logo: "h-5" },
      lg: { tile: "size-11 rounded-xl", logo: "h-7" }
    }.freeze

    def initialize(size: :md)
      @size = SIZES.fetch(size.to_sym)
    end

    def call
      tag.span(class: tile_class, aria: { hidden: true }, data: { brand_mark: true }) do
        render Branding::SapphireLogoComponent.new(size: @size[:logo], decorative: true)
      end
    end

    private

    def tile_class
      "inline-flex shrink-0 items-center justify-center #{@size[:tile]} bg-gradient-to-br from-[#3b147a] to-[#1e103b] " \
        "shadow-sm shadow-violet-950/25 ring-1 ring-inset ring-white/10"
    end
  end
end
