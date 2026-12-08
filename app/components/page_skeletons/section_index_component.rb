# frozen_string_literal: true

module PageSkeletons
  # In-page table of contents for section/heading anchors. Hidden when fewer
  # than two sections are present. variant: :rail (lg sticky) or :chips (mobile).
  class SectionIndexComponent < ApplicationComponent
    VARIANTS = %i[rail chips].freeze

    def initialize(sections:, palette:, variant: :rail)
      @sections = Array(sections).filter_map { |item| normalize(item) }
      @palette = palette
      @variant = VARIANTS.include?(variant.to_sym) ? variant.to_sym : :rail
    end

    attr_reader :sections, :palette

    def render?
      sections.size >= 2
    end

    def chips?
      @variant == :chips
    end

    def rail?
      @variant == :rail
    end

    def nav_classes
      if chips?
        "flex gap-2 overflow-x-auto pb-1 snap-x snap-mandatory [scrollbar-width:thin]"
      else
        "space-y-1"
      end
    end

    def link_classes
      if chips?
        "inline-flex snap-start shrink-0 items-center rounded-full px-3 py-1.5 text-xs font-medium motion-safe:transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-slate-400 #{palette.chip}"
      else
        "flex min-w-0 items-center gap-2 rounded-lg px-2.5 py-2 text-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-slate-400 #{palette.index_link}"
      end
    end

    private

    def normalize(item)
      anchor, title =
        if item.respond_to?(:anchor)
          [item.anchor, item.title]
        elsif item.is_a?(Hash)
          [item[:anchor] || item["anchor"], item[:title] || item["title"]]
        end
      return if anchor.blank? || title.blank?

      { anchor: anchor.to_s, title: title.to_s }
    end
  end
end
