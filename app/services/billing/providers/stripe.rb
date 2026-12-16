# frozen_string_literal: true

module Billing
  module Providers
    class Stripe < TokenAdapter
      INTERACTIVE_STATUSES = %w[requires_payment_method requires_confirmation requires_action].freeze

      class << self
        def setup_kind = :stripe_setup
        def gateway = Payments::Gateways::Stripe

        def correlate(account:, payload:)
          data = payload.deep_stringify_keys
          return unless data["type"].to_s.start_with?("setup_intent.")

          object = data.dig("data", "object") || {}
          id = object.dig("metadata", "billing_payment_method_id")
          return if id.blank?

          method = PaymentMethod.unscoped_by_tenant.find_by(id: id, merchant_account_id: account.id, provider: "stripe")
          raise Payments::Errors::TenantMismatch, "billing setup correlation unavailable" unless method

          [method, object]
        end
      end

      def setup(return_url:)
        if @method.authorization_reference.present?
          intent = query
          return { reference: intent.fetch("id"), setup_intent_id: intent.fetch("id"), psp_customer_id: identity(intent.fetch("customer")),
            action: setup_action(intent) }
        end
        result = Payments::Gateway.billing_vault_card(customer: Providers.platform, payment_method: @method,
          return_url: return_url, merchant_account: @method.merchant_account)
        result.merge(reference: result.fetch(:setup_intent_id))
      end

      # Retrieves the existing intent only; it never creates or replays a setup.
      def pending_action(return_url:)
        intent = query
        raise Payments::Errors::TenantMismatch, "different Stripe customer" unless @method.payments_subscription.payment_method

        setup_action(intent)
      end

      def query
        intent = if @method.authorization_reference.blank?
          Payments::Gateway.billing_find_setup_intent(customer: Providers.platform, payment_method: @method, merchant_account: @method.merchant_account)
        else
          Payments::Gateway.billing_setup_intent(customer: Providers.platform, payment_method: @method, merchant_account: @method.merchant_account)
        end
        return nil unless intent
        metadata = intent.fetch("metadata")
        account = @method.merchant_account
        context = @method.payments_subscription.metadata.fetch("billing_authorization_context", {})
        unless metadata["billing_payment_method_id"].to_s == @method.id.to_s && metadata["billing_customer_id"].to_s == @method.customer_id.to_s &&
            metadata["merchant_account_id"].to_s == account.id.to_s &&
            (context["merchant_id"].blank? || metadata["merchant_id"] == context["merchant_id"]) &&
            (@method.authorization_reference.blank? || intent.fetch("id") == @method.authorization_reference)
          raise Payments::Errors::TenantMismatch, "Stripe setup identity mismatch"
        end
        token = @method.payments_subscription.payment_method
        if token && !(@method.owns_vault_token?(token, owner_id: account.customer_id) && token.psp_customer_id == identity(intent.fetch("customer")))
          raise Payments::Errors::TenantMismatch, "Stripe setup token ownership mismatch"
        end
        intent
      end

      def payload_from_verified_event(event)
        payload = event.payload
        validate_identity!(payload)
        persist_authorization_reference!(payload.fetch("id"))
        query
      end

      def persist_authorization_reference!(reference)
        Billing::Result.transaction(@method.customer) do
          @method.reload
          if @method.authorization_reference.present? && @method.authorization_reference != reference
            raise Payments::Errors::TenantMismatch, "different setup intent"
          end
          @method.update!(authorization_reference: reference)
        end
      end

      def validate_identity!(payload)
        metadata = payload["metadata"] || {}
        context = @method.payments_subscription&.metadata&.fetch("billing_authorization_context", {}) || {}
        unless metadata["billing_payment_method_id"].to_s == @method.id.to_s && metadata["billing_customer_id"].to_s == @method.customer_id.to_s &&
          metadata["merchant_account_id"].to_s == @method.merchant_account_id.to_s &&
          (context["merchant_id"].blank? || metadata["merchant_id"] == context["merchant_id"])
          raise Payments::Errors::TenantMismatch, "Stripe billing metadata mismatch"
        end
      end

      def assert_bound_authorization!(payload)
        raise Payments::Errors::TenantMismatch, "different setup intent" unless @method.authorization_reference == payload["id"]
      end

      def authorization_status(payload)
        case payload["status"]
        when "succeeded" then :approved
        when "canceled" then :revoked
        else :pending
        end
      end

      def psp_customer_id(payload) = identity(payload.fetch("customer"))

      def apply_token!(payload, token)
        card = payload.fetch("payment_method")
        unless card.is_a?(Hash) && card["type"] == "card" && identity(card["customer"]) == token.psp_customer_id && card.dig("card", "last4").present?
          raise Payments::Errors::TenantMismatch, "Stripe token is not bound to billing customer"
        end
        token.update!(psp_payment_method_id: card.fetch("id"), brand: card.dig("card", "brand"), last4: card.dig("card", "last4"),
          exp_month: card.dig("card", "exp_month"), exp_year: card.dig("card", "exp_year"), status: @method.lapsed? ? "removed" : "active")
        token.display_label
      end

      def revoke
        return :pending if @method.authorization_reference.blank?
        token = @method.payments_subscription&.payment_method
        raise Payments::Errors::TenantMismatch, "cannot revoke an unrelated billing token" if token && !@method.owns_vault_token?(token)
        unless token&.confirmed?
          intent = query
          unless %w[succeeded canceled].include?(intent["status"])
            Payments::Gateway.billing_cancel_setup_intent(customer: Providers.platform, payment_method: @method, merchant_account: @method.merchant_account)
          end
          return
        end
        Payments::Gateway.detach_token(customer: Providers.platform, payment_method: token, merchant_account: @method.merchant_account)
      rescue Payments::Errors::ApiError => error
        raise unless error.payload.dig("error", "code") == "resource_missing"
      end

      private

      def setup_action(intent)
        return unless INTERACTIVE_STATUSES.include?(intent.fetch("status"))

        { kind: :stripe_setup, publishable_key: @method.merchant_account.credential(:publishable_key), client_secret: intent.fetch("client_secret") }
      end

      def identity(value) = value.is_a?(Hash) ? value.fetch("id") : value
    end
  end
end
