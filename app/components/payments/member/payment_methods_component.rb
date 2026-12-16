# frozen_string_literal: true

module Payments
  module Member
    # Member self-service: lists saved payment methods (tokenized cards) and
    # provides an "Add card" panel backed by the Stripe SetupIntent flow.
    #
    # All URLs are passed as constructor props — no route helpers are called
    # inside this component, so specs can pass plain strings.
    #
    # Props:
    #   payment_methods:  Array<Payments::PaymentMethod>
    #   setup_intent_url: String — POST endpoint that returns SetupIntent client_secret
    #   create_url:       String — POST endpoint that confirms the vault row
    #   destroy_url_proc: Proc/Method|nil — called with (payment_method) → String URL
    #   publishable_key:  String|nil — Stripe publishable key; nil = not configured
    #   wallets:          Array<{ name:, url: }> — POST endpoints that start wallet vaulting
    class PaymentMethodsComponent < ApplicationComponent
      include ::Member::UsesSiteChrome
      attr_reader :payment_methods, :setup_intent_url, :create_url,
                  :destroy_url_proc, :publishable_key, :wallets

      def initialize(payment_methods:, setup_intent_url:, create_url:,
                     destroy_url_proc: nil, publishable_key: nil, wallets: [])
        @payment_methods  = payment_methods
        @setup_intent_url = setup_intent_url
        @create_url       = create_url
        @destroy_url_proc = destroy_url_proc
        @publishable_key  = publishable_key
        @wallets          = Array(wallets).map { |wallet| wallet.to_h.with_indifferent_access }
      end

      def any_cards?
        payment_methods.any?
      end

      def stripe_configured?
        publishable_key.present?
      end

      def stripe_card_data
        Payments::WidgetData.for("payments--stripe-card",
                                 publishable_key: publishable_key, setup_intent_url: setup_intent_url, create_url: create_url)
      end

      # Returns the destroy URL for a given payment method by calling destroy_url_proc,
      # or nil when no proc is supplied.
      def destroy_url_for(pm)
        destroy_url_proc&.call(pm)
      end

      def expiry_label(pm)
        return if pm.exp_month.blank? || pm.exp_year.blank?

        format("%02d/%d", pm.exp_month.to_i, pm.exp_year.to_i)
      end

      def wallet_name(wallet)
        wallet[:name]
      end

      def wallet_url(wallet)
        wallet[:url]
      end
    end
  end
end
