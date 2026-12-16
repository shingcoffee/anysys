# frozen_string_literal: true

module Billing
  module OneTimeProviders
    def self.call(currency:)
      Providers.platform_gateways(currency).filter_map do |gateway|
        Providers.descriptor(gateway) if gateway.capabilities.include?(:one_time)
      end
    end
  end
end
