# frozen_string_literal: true

module Member
  # The member's account switcher in the sidebar footer: avatar, name and
  # email as the trigger, opening upward into the account pages (the
  # navigation's account items) and sign-out.
  class UserMenuComponent < ApplicationComponent
    include UsesSiteChrome

    SIGN_OUT_ICON = SettingRowComponent::ICON_PATHS[:sign_out]

    def initialize(customer:, user:, items:, current_key: nil, link_data: {})
      @customer    = customer
      @user        = user
      @items       = items
      @current_key = current_key
      @link_data   = link_data
    end

    attr_reader :customer, :user, :items, :link_data

    def initials
      "#{user.first_name.to_s[0]}#{user.last_name.to_s[0]}".upcase
    end

    def current?(item) = item.key == @current_key

    # On an account page the trigger stands in for the menu entry.
    def active? = items.any? { |item| current?(item) }

    def icon_path(item)
      SidebarComponent::ICON_PATHS.fetch(item.icon&.to_sym, SidebarComponent::ICON_PATHS[:user])
    end

    def sign_out_path
      "/auth/sign_out"
    end
  end
end
