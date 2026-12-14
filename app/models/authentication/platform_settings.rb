# frozen_string_literal: true

module Authentication
  # Singleton platform-owner knobs for authentication. Survives feature-module
  # `register!` schema rewrites. Seeded on first read with customer sign-up on.
  class PlatformSettings < ApplicationRecord
    include AppCacheExpiry

    self.table_name = "authentication_platform_settings"

    CACHE_KEY = "customer_signup_enabled"

    def self.instance
      first || create!(allow_customer_signup: true)
    end

    def self.customer_signup_enabled?
      AppCache.platform.fetch(CACHE_KEY) { instance.allow_customer_signup? }
    end

    def expire_app_cache
      AppCache.platform.expire(CACHE_KEY)
    end
  end
end
