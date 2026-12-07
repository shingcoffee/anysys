# frozen_string_literal: true

module Member
  # Hairline card in the public-site theme. density :default keeps the
  # card padding, :compact tightens it, :flush removes it for tables and
  # row lists. Optional header_action sits beside the title; an optional
  # footer is a tinted action bar along the bottom edge.
  class PageSectionComponent < ApplicationComponent
    include UsesSiteChrome
    DENSITY_CLASSES = {
      default: "",
      compact: "p-5",
      flush:   "p-0 overflow-hidden"
    }.freeze

    FOOTER_BLEED = {
      default: "-mx-5 -mb-5 mt-6 sm:-mx-6 sm:-mb-6",
      compact: "-mx-5 -mb-5 mt-5",
      flush:   ""
    }.freeze

    renders_one :header_action
    renders_one :footer

    def initialize(title: nil, description: nil, density: :default)
      unless DENSITY_CLASSES.key?(density)
        raise ArgumentError, "unknown density: #{density.inspect} (expected #{DENSITY_CLASSES.keys.inspect})"
      end

      @title       = title
      @description = description
      @density     = density
    end

    attr_reader :title, :description, :density

    def section_classes
      chrome.card_class(density)
    end

    def header_classes
      spacing = density == :flush ? "px-5 py-4 sm:px-6" : "mb-5 pb-4"
      "flex items-start justify-between gap-4 border-b #{spacing} #{chrome.hairline_class}"
    end

    def footer_classes
      "#{chrome.card_footer_class} rounded-b-xl #{FOOTER_BLEED.fetch(density)}"
    end
  end
end
