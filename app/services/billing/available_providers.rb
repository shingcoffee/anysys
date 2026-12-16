# frozen_string_literal: true

module Billing
  module AvailableProviders
    def self.call(customer:, currency:, interval: nil)
      gateways = Providers.platform_gateways(currency)
      return [] if gateways.empty?

      interval ||= Entitlements.current_subscription(customer: customer)&.interval || "monthly"
      mode = Payments::CredentialResolver.default_mode
      gateways.filter_map do |gateway|
        adapter = Providers.adapter_class(gateway.key)
        caps = gateway.capabilities
        next unless adapter && caps.include?(:recurring) && (caps.include?(:billing_agreements) || caps.include?(:tokenized_cards))
        next unless adapter.available?(currency: currency, interval: interval)

        account = Payments::MerchantAccount.unscoped_by_tenant.active.find_by(
          customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID, provider: gateway.key.to_s, mode: mode
        )
        next unless gateway.recurring_ready?(account)

        Providers.descriptor(gateway, setup_kind: adapter.setup_kind)
      end
    end
  end
end
