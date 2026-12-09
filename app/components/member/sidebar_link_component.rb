# frozen_string_literal: true

module Member
  # One Member::SidebarComponent entry: icon and label, with an accent rail
  # when it is the current page.
  class SidebarLinkComponent < ApplicationComponent
    include UsesSiteChrome

    def initialize(item:, customer:, current:, data: {})
      @item     = item
      @customer = customer
      @current  = current
      @data     = data
    end

    attr_reader :item, :data

    def current? = @current

    def href = item.path_for(@customer)

    def icon_path
      SidebarComponent::ICON_PATHS.fetch(item.icon&.to_sym, SidebarComponent::ICON_PATHS[:rectangle_stack])
    end
  end
end
