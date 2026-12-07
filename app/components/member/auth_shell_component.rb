# frozen_string_literal: true

module Member
  # Centered single-column shell for /auth/* surfaces (sign-in, sign-up,
  # password recovery): the brand mark and customer name, page title and
  # optional subtitle, then the form on one card, in the same brand chrome
  # as /:cid/member.
  class AuthShellComponent < ApplicationComponent
    include UsesSiteChrome

    def initialize(customer:, title:, subtitle: nil)
      @customer = customer
      @title    = title
      @subtitle = subtitle
    end

    attr_reader :customer, :title, :subtitle

    def brand_name
      customer&.name.presence || t("member.auth_shell.portal_name")
    end
  end
end
