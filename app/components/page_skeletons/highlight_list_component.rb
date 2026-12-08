# frozen_string_literal: true

module PageSkeletons
  class HighlightListComponent < ApplicationComponent
    # +dark+ is for list / strip highlights sitting directly on a dark backdrop.
    def initialize(highlights:, palette:, on_brand: false, compact: false, variant: :list, collapse_below_lg: false, centered: false,
                   dark: false)
      @highlights = Array(highlights)
      @palette = palette
      @on_brand = on_brand
      @dark = dark
      @compact = compact
      @variant = variant.to_sym
      @collapse_below_lg = collapse_below_lg
      @centered = centered
    end

    attr_reader :highlights, :palette

    def render?
      highlights.any?
    end

    def on_brand?
      @on_brand
    end

    def compact?
      @compact
    end

    def dark?
      @dark && !on_brand? && !chips?
    end

    def chips?
      @variant == :chips
    end

    def strip?
      @variant == :strip
    end

    def list_classes
      if chips?
        @centered ? "flex flex-wrap justify-center gap-2" : "flex flex-wrap gap-2"
      elsif strip?
        "mt-6 grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4"
      elsif on_brand?
        "relative mt-10 grid gap-3 sm:grid-cols-3 lg:mt-10 lg:grid-cols-1 lg:gap-4"
      else
        "mt-6 grid gap-3"
      end
    end

    def item_classes
      if chips?
        chip_item_classes
      elsif on_brand?
        "flex min-w-0 items-center gap-3 rounded-xl bg-white/5 p-3 ring-1 ring-white/10 sm:flex-col sm:items-start sm:gap-2.5 sm:p-3.5 lg:flex-row lg:items-center lg:gap-3.5 lg:bg-transparent lg:p-0 lg:ring-0"
      else
        "flex min-w-0 items-start gap-3"
      end
    end

    def icon_wrap_classes
      if on_brand? || dark?
        "inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-white/10 ring-1 ring-white/15"
      else
        "inline-flex size-9 shrink-0 items-center justify-center rounded-lg #{palette.icon_tile}"
      end
    end

    def icon_css
      if chips?
        on_brand? ? "size-3.5 shrink-0 text-white/80" : "size-3.5 shrink-0"
      else
        on_brand? || dark? ? "size-4 text-white/80" : "size-4"
      end
    end

    def title_classes
      if chips?
        "min-w-0 break-words"
      elsif on_brand?
        "min-w-0 break-words text-sm font-medium text-white"
      elsif dark?
        "min-w-0 break-words text-sm font-medium text-slate-100"
      else
        "min-w-0 break-words text-sm font-medium text-slate-900"
      end
    end

    def body_classes
      if on_brand?
        "mt-0.5 hidden text-xs leading-relaxed text-white/70 lg:block"
      elsif collapse_below_lg?
        "mt-0.5 hidden text-xs leading-relaxed #{dark? ? 'text-slate-400' : 'text-slate-500'} lg:block"
      else
        "mt-0.5 min-w-0 break-words text-xs leading-relaxed #{dark? ? 'text-slate-400' : 'text-slate-500'}"
      end
    end

    def show_body?(highlight)
      highlight[:body].present? && !compact? && !chips?
    end

    private

    def collapse_below_lg?
      @collapse_below_lg
    end

    def chip_item_classes
      if on_brand?
        "inline-flex max-w-full min-w-0 items-center gap-1.5 rounded-full px-3 py-1 text-xs font-medium #{palette.chip_on_brand}"
      else
        "inline-flex max-w-full min-w-0 items-center gap-1.5 rounded-full px-3 py-1 text-xs font-medium #{palette.chip}"
      end
    end
  end
end
