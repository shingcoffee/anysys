# frozen_string_literal: true

module Billing
  module Admin
    # Shared state for the customer billing payment-method surfaces: stored
    # methods with server-supplied charge readiness, the setup descriptors of
    # the providers that can be added, and the routes acting on them.
    class PaymentMethodComponent < ApplicationComponent
      include Presentation

      STATUS_BADGE_MAP = {
        "pending" => :warning,
        "active"  => :success,
        "failed"  => :danger,
        "removed" => :default
      }.freeze

      def initialize(payment_methods:, customer_id:, currency: nil, provider_options: nil, payment_method_readiness: {},
                     authorization: nil, request_key: nil, form: nil, pagination: nil, page_path: nil)
        @payment_methods = Array(payment_methods)
        @customer_id = customer_id.to_s
        @currency, @authorization, @form = currency, authorization, form
        @provider_options = provider_options || []
        @payment_method_readiness = payment_method_readiness || {}
        @request_key = request_key.presence || form_value(:request_key).presence || SecureRandom.uuid
        @pagination, @page_path = pagination, page_path
      end

      attr_reader :payment_methods, :customer_id, :currency, :provider_options, :payment_method_readiness,
                  :authorization, :request_key, :form, :pagination, :page_path

      def has_methods? = payment_methods.any?
      def has_providers? = provider_options.any?

      def status_variant(status) = STATUS_BADGE_MAP.fetch(status.to_s, :default)

      def status_label(status)
        key = status.to_s
        Billing::PaymentMethod::STATUSES.include?(key) ? I18n.t("comp_billing.payment_method.statuses.#{key}") : key
      end

      def humanized_provider(key) = provider_label(key, provider_options)

      def readiness(payment_method)
        payment_method_readiness[payment_method.id] || payment_method_readiness[payment_method.id.to_s] || {}
      end

      def ready?(payment_method)
        payment_method.status == "active" && fact(readiness(payment_method), :charge_ready) == true
      end

      def eligible_provider?(key)
        provider_options.any? { |option| fact(option, :key).to_s == key.to_s && fact(option, :enabled) != false }
      end

      def destroy_path(payment_method) = helpers.admin_settings_billing_payment_method_path(customer_id, payment_method)
      def make_default_path(payment_method) = helpers.make_default_admin_settings_billing_payment_method_path(customer_id, payment_method)
      def authorization_path(payment_method) = helpers.authorization_admin_settings_billing_payment_method_path(customer_id, payment_method)
      def create_path = helpers.admin_settings_billing_payment_methods_path(customer_id)
      def setup_intent_path = helpers.setup_intent_admin_settings_billing_payment_methods_path(customer_id)
    end
  end
end
