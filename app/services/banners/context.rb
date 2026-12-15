# frozen_string_literal: true

module Banners
  # Who is looking at which tenant's shell, from which page. `request_path` may
  # be nil (e.g. no usable referer), so sources treat it as optional.
  class Context
    attr_reader :user, :customer, :request_path, :now

    def self.for_request(user:, customer:, request_path:)
      new(user: user, customer: customer, request_path: request_path,
          platform_owner_context: Current.platform_owner_context?)
    end

    def initialize(user:, customer:, request_path: nil, platform_owner_context: false, now: Time.current)
      @user = user
      @customer = customer
      @request_path = request_path
      @platform_owner_context = platform_owner_context
      @now = now
    end

    def platform_owner_context? = @platform_owner_context == true

    def viewer? = user.present? && customer.present?

    def dismissed?(key) = dismissed_keys.include?(key)

    def dismissed_keys
      @dismissed_keys ||=
        viewer? ? BannerDismissal.active_keys(user_id: user.id, customer_id: customer.id, now: now) : Set.new
    end
  end
end
