# frozen_string_literal: true

module Billing
  module Admin
    # Payment-method authorization panel: the method's status, its pending
    # provider step and the providers that can be added.
    class PaymentAuthorizationComponent < PaymentMethodComponent
      def initialize(customer_id:, provider_options: nil, currency: nil, authorization: nil, request_key: nil, payment_method: nil)
        super(payment_methods: [], customer_id: customer_id, provider_options: provider_options, currency: currency,
              authorization: authorization, request_key: request_key)
        @payment_method = payment_method
      end

      attr_reader :payment_method

      def enabled_provider_options
        provider_options.select { |option| fact(option, :enabled) != false }
      end

      def addable_provider_options
        enabled_provider_options.reject { |option| pay_and_sign?(option) }
      end

      def pay_and_sign_provider_options
        enabled_provider_options.select { |option| pay_and_sign?(option) }
      end

      def pay_and_sign?(option)
        fact(option, :setup_kind).to_s == "pay_and_sign"
      end

      def disabled_provider_options
        provider_options.select { |option| fact(option, :enabled) == false }
      end

      def authorization_provider
        payment_method&.provider.presence || fact(authorization, :provider).presence || "alipay"
      end

      def confirmation_url
        fact(authorization, :confirmation_url).presence ||
          (payment_method && helpers.confirmation_admin_settings_billing_payment_method_path(customer_id, payment_method))
      end

      def authorization_action
        stripe = fact(authorization, :kind).to_s == "stripe_setup"
        hint =
          if stripe
            I18n.t("settings_billing.payment_methods.stripe_setup_hint")
          elsif fact(authorization, :kind).to_s == "redirect"
            I18n.t("settings_billing.payment_methods.authorize_redirect_hint", provider: humanized_provider(authorization_provider))
          end
        AuthorizationActionComponent.new(
          action: authorization, provider: authorization_provider, hint: hint,
          submit_label: I18n.t(stripe ? "comp_payments.member.payment_methods.save_card" : "common.actions.continue"),
          confirmation_url: confirmation_url, setup_intent_url: setup_intent_path, request_key: request_key,
          result_url: fact(authorization, :result_url).presence ||
                      helpers.admin_settings_billing_payment_methods_url(customer_id, authorization_request_key: request_key)
        )
      end
    end
  end
end
