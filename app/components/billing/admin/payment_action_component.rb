# frozen_string_literal: true

module Billing
  module Admin
    # Mounts the provider step that completes a started invoice payment: the
    # Stripe card form (or its SCA challenge), PayPal buttons, a WeChat Pay /
    # Alipay QR code, an H5 hand-off or an in-app JSAPI call.
    class PaymentActionComponent < ApplicationComponent
      include Presentation

      KINDS = %i[stripe_card stripe_sca paypal_buttons qr h5 jsapi].freeze

      def initialize(action:, amount:, currency:, status_url:, result_url:)
        @action = action
        @amount = amount
        @currency = currency
        @status_url = status_url
        @result_url = result_url
      end

      attr_reader :action, :amount, :currency, :status_url, :result_url

      def render? = KINDS.include?(kind)

      def kind = fact(action, :kind)&.to_sym

      def provider_key = fact(action, :provider).presence || (kind.in?(%i[stripe_card stripe_sca]) ? "stripe" : kind.to_s)

      def stripe_data
        stripe_card_data(publishable_key: fact(action, :publishable_key), client_secret: fact(action, :client_secret),
                         result_url: result_url)
      end

      def paypal_data
        stimulus_data("payments--paypal-buttons",
                      client_id: fact(action, :client_id), paypal_order_id: fact(action, :paypal_order_id),
                      currency: currency.to_s, status_url: status_url, result_url: result_url)
      end

      def qr_data = stimulus_data("payments--qr-poll", status_url: status_url, result_url: result_url)

      def jsapi_data
        params = fact(action, :jsapi_params)
        stimulus_data("payments--jsapi-invoker",
                      provider: provider_key, params: params.is_a?(String) ? params : (params || {}).to_json,
                      result_url: result_url)
      end

      def h5_url = fact(action, :url)

      def qr_svg = ::Payments::QrSvg.render(fact(action, :code_url))
    end
  end
end
