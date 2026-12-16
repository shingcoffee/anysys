# frozen_string_literal: true

module Payments
  # Registry of payment gateway integrations. Each gateway subclass calls
  # `register!` when loaded; the registry then exposes them by key. Customers
  # may enable any subset of registered gateways for their tenant by activating
  # the matching Payments::MerchantAccount row.
  #
  # Unlike the Sms/Email/Captcha registries there is no "default" gateway —
  # customers pick per-tenant — so this registry is built with `defaults: false`.
  #
  # Usage:
  #   Payments::Gateways.for(key)               #=> the registered gateway class (raises when unknown)
  #   Payments::Gateways.find(key)              #=> the registered gateway class, or nil
  #   Payments::Gateways.display_name_for(key)  #=> its display name, or the raw key
  #   Payments::Gateways.keys                   #=> registered vendor keys
  #   Payments::Gateways.all                    #=> registered gateway classes
  module Gateways
    extend PluginRegistry.build(label: "payment gateway", dir: "app/services/payments/gateways", defaults: false)

    def self.find(key)
      self.for(key.to_s) if keys.include?(key.to_s.to_sym)
    end

    def self.display_name_for(key)
      find(key)&.display_name || key.to_s
    end
  end
end
