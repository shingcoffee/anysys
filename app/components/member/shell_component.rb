# frozen_string_literal: true

module Member
  # Shell for /:cid/member/* pages: a sticky left sidebar on desktop (a
  # drawer below lg), a slim top bar with language and account menus, and
  # the content column, all in the customer's public website theme.
  class ShellComponent < ApplicationComponent
    include UsesSiteChrome

    CONTAINER_CLASSES = {
      default: "w-full max-w-6xl mx-auto min-w-0 px-4 sm:px-6 lg:px-10",
      narrow:  "w-full max-w-3xl mx-auto min-w-0 px-4 sm:px-6 lg:px-10",
      edge:    "w-full min-w-0"
    }.freeze

    def initialize(customer:, user:, container_width: :default)
      unless CONTAINER_CLASSES.key?(container_width)
        raise ArgumentError,
              "Unknown container_width: #{container_width.inspect} (expected one of #{CONTAINER_CLASSES.keys.inspect})"
      end

      @customer        = customer
      @user            = user
      @container_width = container_width
    end

    attr_reader :customer, :user, :container_width

    def container_classes
      CONTAINER_CLASSES.fetch(container_width)
    end

    def sidebar_args
      { customer: customer, user: user, sections: menu_sections, account_items: account_items, current_key: current_key }
    end

    def current_item
      (nav_items + account_items).find { |item| item.key == current_key }
    end

    # Label of the domain section listing the current item, for the breadcrumb.
    def current_section_label
      menu_sections.find { |section| section.items.include?(current_item) }&.label
    end

    def home_item
      nav_items.find { |item| item.key == :builtin_home }
    end

    # Home, then the current section unless that section is home itself.
    def breadcrumb_parent
      home_item unless current_item.nil? || current_item == home_item
    end

    def home_path
      "/#{customer.id}/member"
    end

    private

    def nav_items = sections.first
    def account_items = sections.last

    def sections
      @sections ||= Member::Navigation.sections_for(user)
    end

    def menu_sections
      @menu_sections ||= Member::Navigation::Sections.call(nav_items, customer: customer)
    end

    def current_key
      @current_key ||= Member::Navigation.current_key(nav_items + account_items, customer: customer, path: helpers.request.path)
    end
  end
end
