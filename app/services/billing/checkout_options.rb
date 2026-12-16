# frozen_string_literal: true

module Billing
  # The ways to pay a subscription checkout. "saved" charges the default
  # payment method. A provider pays the invoice and, when renewals are
  # collected automatically and it supports them, is kept for renewals too:
  # :pay_and_sign providers sign while paying, :setup providers are saved
  # first and then charged. Read before enrollment (for a plan) or after it
  # (for the initial invoice).
  class CheckoutOptions
    SAVED = "saved"

    Option = Data.define(:key, :one_time, :renewal, :payment_method) do
      def saved? = key == SAVED
      def setup? = renewal == :setup
    end

    def self.for_plan(customer:, plan:, currency:)
      new(customer: customer, currency: currency, interval: plan.interval,
          gateway: PlanChangePolicy.settings.collection_mode == "gateway").call
    end

    def self.for_invoice(invoice)
      new(customer: invoice.customer, currency: invoice.currency, interval: invoice.renewal_interval,
          gateway: invoice.effective_collection_mode == "gateway", invoice: invoice).call
    end

    def initialize(customer:, currency:, interval:, gateway:, invoice: nil)
      @customer, @currency, @interval, @gateway, @invoice = customer, currency, interval, gateway, invoice
    end

    def call
      renewal = renewal_kinds
      one_time = OneTimeProviders.call(currency: @currency).map { |entry| entry[:key] }
      providers = (one_time | renewal.keys).filter_map do |key|
        next if renewal[key] == :pay_and_sign && !one_time.include?(key)

        Option.new(key: key, one_time: one_time.include?(key), renewal: renewal[key], payment_method: nil)
      end
      [saved_option(renewal), *providers].compact
    end

    private

    def renewal_kinds
      return {} unless @gateway

      AvailableProviders.call(customer: @customer, currency: @currency, interval: @interval).to_h do |entry|
        [entry[:key], entry[:setup_kind] == :pay_and_sign ? :pay_and_sign : :setup]
      end
    end

    def saved_option(renewal)
      method = PaymentMethod.unscoped_by_tenant.where(customer_id: @customer.id).default_method.first if @gateway
      return unless method && renewal.key?(method.provider) &&
                    Providers.readiness_reason(payment_method: method, invoice: @invoice).nil?

      Option.new(key: SAVED, one_time: false, renewal: nil, payment_method: method)
    end
  end
end
