# frozen_string_literal: true

module Member
  # One Member::SidebarComponent entry. :item is a top-level row with its
  # icon; :sub is a text-only row nested under a collapsible parent. Both
  # carry an accent rail when they are the current page.
  class SidebarLinkComponent < ApplicationComponent
    include UsesSiteChrome

    VARIANTS = %i[item sub].freeze

    def initialize(item:, customer:, current:, variant: :item, data: {})
      raise ArgumentError, "unknown variant: #{variant.inspect}" unless VARIANTS.include?(variant)

      @item     = item
      @customer = customer
      @current  = current
      @variant  = variant
      @data     = data
    end

    attr_reader :item, :data

    def current? = @current
    def sub? = @variant == :sub

    def href = item.path_for(@customer)

    def link_class
      sub? ? chrome.sidebar_sub_link_class(current: current?) : chrome.sidebar_link_class(current: current?)
    end

    def indicator_class
      sub? ? chrome.sidebar_sub_indicator_class : chrome.sidebar_indicator_class
    end

    def icon_path
      SidebarComponent::ICON_PATHS.fetch(item.icon&.to_sym, SidebarComponent::ICON_PATHS[:rectangle_stack])
    end
  end
end
