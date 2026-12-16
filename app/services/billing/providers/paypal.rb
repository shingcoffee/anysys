# frozen_string_literal: true

module Billing
  module Providers
    class Paypal < TokenAdapter
      APPROVAL_KEY = "billing_setup_approval"

      class << self
        def setup_kind = :redirect
        def gateway = Payments::Gateways::Paypal

        def not_found?(payload, error = nil)
          payload["name"].to_s == "RESOURCE_NOT_FOUND" || payload["name"].to_s == "404" ||
            error&.code.to_i == 404
        end

        def token_attributes = { brand: "paypal" }

        def correlate(account:, payload:)
          data = payload.deep_stringify_keys
          return unless data["event_type"] == "VAULT.PAYMENT-TOKEN.DELETED"

          token_id = data.dig("resource", "id")
          return if token_id.blank?

          token = Payments::PaymentMethod.unscoped_by_tenant.find_by(
            provider: "paypal", customer_id: account.customer_id, psp_payment_method_id: token_id
          )
          return unless token&.billing_token?

          mandate = Payments::Subscription.unscoped_by_tenant.find_by(
            payment_method_id: token.id, managed_by: "billing", customer_id: account.customer_id
          )
          return unless mandate

          method = PaymentMethod.unscoped_by_tenant.find_by(
            payments_subscription_id: mandate.id, merchant_account_id: account.id, provider: "paypal"
          )
          return unless method

          [method, data]
        end
      end

      def setup(return_url:)
        result = Payments::Gateway.start_wallet_setup(
          customer: Providers.platform, provider: "paypal",
          reference: "bpm-#{@method.customer_id}-#{@method.id}",
          return_url: return_url, cancel_url: return_url, merchant_account: @method.merchant_account
        )
        { reference: result.fetch(:setup_id), psp_customer_id: result[:psp_customer_id],
          action: { kind: :redirect, url: result.fetch(:approve_url) } }
      end

      # The approval link belongs to one setup token; another setup could never
      # activate the stored authorization reference.
      def remember_approval!(setup)
        mandate = @method.payments_subscription
        approval = { "reference" => setup.fetch(:reference), "url" => setup.fetch(:action).fetch(:url) }
        mandate.update!(metadata: mandate.metadata.merge(APPROVAL_KEY => approval))
      end

      def pending_action(return_url:)
        approval = @method.payments_subscription.metadata[APPROVAL_KEY]
        return unless approval.is_a?(Hash) && approval["url"].present? && approval["reference"] == @method.authorization_reference

        { kind: :redirect, url: approval["url"] }
      end

      def query
        token = @method.payments_subscription.payment_method
        return nil unless token

        if token.confirmed?
          return {
            "status" => "approved",
            "id" => @method.authorization_reference,
            "customer" => { "id" => token.psp_customer_id },
            "psp_customer_id" => token.psp_customer_id,
            "psp_payment_method_id" => token.psp_payment_method_id
          }
        end

        result = Payments::Gateway.complete_wallet_setup(
          customer: Providers.platform, payment_method: token,
          request_id: "bpm-#{@method.id}", merchant_account: @method.merchant_account
        ).stringify_keys
        result.merge(
          "id" => @method.authorization_reference,
          "customer" => { "id" => result["psp_customer_id"] }
        )
      end

      def payload_from_verified_event(event)
        payload = event.payload
        return payload if payload["event_type"] == "VAULT.PAYMENT-TOKEN.DELETED"

        query
      end

      def validate_identity!(payload)
        if payload["event_type"] == "VAULT.PAYMENT-TOKEN.DELETED"
          token = @method.payments_subscription&.payment_method
          unless token&.psp_payment_method_id.present? && token.psp_payment_method_id == payload.dig("resource", "id")
            raise Payments::Errors::TenantMismatch, "PayPal billing token does not match the vault event"
          end
          return
        end

        unless payload["id"].to_s == @method.authorization_reference.to_s
          raise Payments::Errors::TenantMismatch, "different PayPal setup token"
        end
        token = @method.payments_subscription&.payment_method
        remote = psp_customer_id(payload)
        stored = token&.psp_customer_id
        if stored.present? && remote.present? && stored != remote
          raise Payments::Errors::TenantMismatch, "PayPal setup token customer does not match the stored customer"
        end
      end

      def assert_bound_authorization!(payload)
        validate_identity!(payload)
      end

      def authorization_status(payload)
        return :revoked if payload["event_type"] == "VAULT.PAYMENT-TOKEN.DELETED"

        case payload["status"].to_s
        when "approved", "APPROVED", "VAULTED", "TOKENIZED" then :approved
        when "failed", "canceled", "cancelled" then :revoked
        else :pending
        end
      end

      def psp_customer_id(payload)
        payload["psp_customer_id"].presence || payload.dig("customer", "id")
      end

      def apply_token!(payload, token)
        psp_id = payload["psp_payment_method_id"]
        raise Payments::Errors::TenantMismatch, "PayPal payment token is missing" if psp_id.blank?

        token.update!(psp_payment_method_id: psp_id, brand: "paypal", last4: nil, exp_month: nil, exp_year: nil,
          psp_customer_id: psp_customer_id(payload).presence || token.psp_customer_id,
          status: @method.lapsed? ? "removed" : "active")
        token.display_label
      end

      def revoke
        return :pending if @method.authorization_reference.blank?
        token = @method.payments_subscription&.payment_method
        raise Payments::Errors::TenantMismatch, "cannot revoke an unrelated billing token" if token && !@method.owns_vault_token?(token)
        return unless token&.confirmed?

        Payments::Gateway.detach_token(customer: Providers.platform, payment_method: token, merchant_account: @method.merchant_account)
      rescue Payments::Errors::ApiError => error
        raise unless self.class.not_found?(error.payload.is_a?(Hash) ? error.payload : {}, error)
      end
    end
  end
end
