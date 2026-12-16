# frozen_string_literal: true

module Billing
  module PaymentAuthorization
    # Construct this only after the shared webhook dispatcher has verified the
    # signature with this exact merchant account, or after our server query.
    VerifiedEvent = Data.define(:merchant_account_id, :provider, :payload)

    class << self
      def verified_event(account:, payload:)
        VerifiedEvent.new(merchant_account_id: account.id, provider: account.provider,
          payload: Billing::Result.freeze_value(payload.deep_stringify_keys.deep_dup))
      end

      # A tenant administrator, or the platform owner acting from the platform customer.
      def authorizer?(actor, customer_id)
        return false unless actor

        (actor.admin? && actor.customer_id == customer_id) ||
          (actor.owner? && actor.customer_id == Collector::PLATFORM_OWNER_CUSTOMER_ID)
      end

      # Shared signed webhook hook. nil means the event is not a billing setup
      # or agreement. A non-nil Result must be projected before ACK/processed.
      def handle_verified_event!(account:, payload:)
        klass = Providers.adapter_class(account.provider)
        return nil unless klass

        correlated = klass.correlate(account: account, payload: payload.deep_stringify_keys)
        return nil unless correlated

        method, data = correlated
        confirm!(payment_method: method, verified_event: verified_event(account: account, payload: data))
      end

      def confirm!(payment_method:, verified_event: nil)
        if verified_event
          payload = verified_payload(payment_method, verified_event)
        else
          payload = queried_payload(payment_method)
          return Billing::Result.new(status: :pending, payment_method: payment_method) unless payload
        end
        apply_authorization!(payment_method, payload.deep_stringify_keys)
      rescue Payments::Errors::TransportError, Payments::Errors::CredentialsMissing
        Billing::Result.new(status: :pending, payment_method: payment_method, reason: :authorization_unknown)
      rescue Payments::Errors::ApiError
        Billing::Result.new(status: :pending, payment_method: payment_method, reason: :authorization_unavailable)
      end

      # Existing Payments token/agreement callback can call this after its own
      # projection. With no verified envelope we confirm using a server query.
      def sync_payment_method!(payment_method: nil, subscription: nil, mandate: nil, verified_event: nil)
        mandate ||= subscription
        method = if payment_method.is_a?(Billing::PaymentMethod)
          payment_method
        else
          mandate ||= Payments::Subscription.unscoped_by_tenant.find_by(payment_method_id: payment_method&.id, managed_by: "billing")
          PaymentMethod.unscoped_by_tenant.find_by(payments_subscription_id: mandate&.id) if mandate
        end
        return nil unless method
        confirm!(payment_method: method, verified_event: verified_event)
      end

      # Read query for C's authorized GET: no activation writes, no browser
      # proof, and no provider write (a new setup could not activate the
      # stored authorization reference).
      def action_for(payment_method:, return_url:)
        method = payment_method
        return nil unless method.status.in?(%w[pending failed]) && method.removed_at.nil? && !method.authorization_expired?
        return nil unless method.merchant_account && method.authorization_reference.present?
        validate_mandate!(method, method.payments_subscription)
        adapter = Providers.for(method)
        return nil if adapter.class.setup_kind == :redirect && !offered?(method)

        adapter.pending_action(return_url: return_url)
      rescue Payments::Errors::Error
        nil
      end

      def ensure_billing_token!(method, psp_customer_id)
        mandate = method.payments_subscription
        token = mandate.payment_method
        unless token
          attrs = {
            customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID, user_id: nil,
            billing_customer_id: method.customer_id, billing_authorized_by_id: method.authorized_by_id,
            provider: method.provider, psp_customer_id: psp_customer_id,
            psp_payment_method_id: "pending:#{method.authorization_reference}", status: "active", is_default: false
          }
          attrs.merge!(Providers.adapter_class(method.provider)&.token_attributes || {})
          token = Payments::PaymentMethod.create!(attrs)
          mandate.update!(payment_method: token)
        end
        unless method.owns_vault_token?(token) && (psp_customer_id.blank? || token.psp_customer_id == psp_customer_id)
          raise Payments::Errors::TenantMismatch, "billing vault token ownership mismatch"
        end
        token
      end

      private

      def verified_payload(method, event)
        adapter = Providers.for(method)
        unless event.is_a?(VerifiedEvent) && event.merchant_account_id == method.merchant_account_id && event.provider == method.provider
          raise Payments::Errors::TenantMismatch, "unverified or mismatched billing authorization"
        end
        adapter.payload_from_verified_event(event)
      end

      # A Stripe setup can be found before its reference is known; other
      # providers stay pending until setup recorded one.
      def queried_payload(method)
        adapter = Providers.for(method)
        stripe_setup = adapter.class.setup_kind == :stripe_setup
        return if method.authorization_reference.blank? && !stripe_setup

        payload = adapter.query
        if payload && stripe_setup && method.authorization_reference.blank?
          adapter.validate_identity!(payload)
          adapter.persist_authorization_reference!(payload.fetch("id"))
        end
        payload
      end

      def apply_authorization!(method, payload)
        Billing::Result.transaction(method.customer) do
          method.reload
          adapter = Providers.for(method)
          mandate = method.payments_subscription
          validate_mandate!(method, mandate)
          adapter.validate_identity!(payload)
          adapter.assert_bound_authorization!(payload)
          status = adapter.authorization_status(payload)
          next revoke!(method, mandate) if status == :revoked
          next Billing::Result.new(status: :pending, payment_method: method) unless status == :approved
          if Payments::Subscription::TERMINAL_STATUSES.include?(mandate.status) && !method.removed?
            method.update!(status: "failed", is_default: false, failure_code: "authorization_revoked")
            next Billing::Result.invalid(:authorization_revoked, payment_method: method)
          end
          label = record_credential!(adapter, method, mandate, payload)
          next retire_lapsed!(method, mandate) if method.lapsed?

          activate!(method, mandate, label)
        end
      end

      def revoke!(method, mandate)
        mandate.update!(status: "cancelled", cancelled_at: Time.current, next_charge_at: nil)
        method.update!(status: method.removed? ? "removed" : "failed", is_default: false, failure_code: "authorization_revoked")
        Billing::Result.invalid(:authorization_revoked, payment_method: method)
      end

      # Returns the display label of the token or agreement now on file.
      def record_credential!(adapter, method, mandate, payload)
        if adapter.class.kind == :token
          token = ensure_billing_token!(method, adapter.psp_customer_id(payload))
          return adapter.apply_token!(payload, token)
        end
        attrs = adapter.agreement_attributes(payload)
        mandate.update!(psp_agreement_id: attrs.fetch(:psp_agreement_id))
        if attrs[:ceiling].present?
          granted = BigDecimal(attrs[:ceiling].to_s)
          raise Payments::Errors::TenantMismatch, "invalid Alipay authorization ceiling" unless granted.positive?
          mandate.update!(amount: [mandate.amount, granted].min)
        end
        mandate.update!(metadata: mandate.metadata.merge(attrs[:metadata].stringify_keys)) if attrs[:metadata].present?
        attrs[:label]
      end

      def retire_lapsed!(method, mandate)
        mandate.update!(status: "cancelled", next_charge_at: nil, cancelled_at: mandate.cancelled_at || Time.current)
        method.update!(status: "removed", removed_at: method.removed_at || Time.current, is_default: false,
          revocation_state: "pending", revocation_next_attempt_at: Time.current)
        Billing::Result.invalid(:method_removed, payment_method: method)
      end

      def activate!(method, mandate, label)
        mandate.update!(status: "active", signed_at: mandate.signed_at || Time.current, next_charge_at: nil)
        method.update!(status: "active", authorized_at: method.authorized_at || Time.current, display_label: label, failure_code: nil)
        promote_requested_default!(method) if method.requested_default
        method.save! if method.changed?
        Billing::Result.new(status: :active, payment_method: method)
      end

      # A later accepted setup supersedes an older pending default request.
      def promote_requested_default!(method)
        scope = PaymentMethod.unscoped_by_tenant.where(customer_id: method.customer_id)
        return if scope.where(requested_default: true).where("id > ?", method.id).where.not(status: %w[removed failed]).exists?
        return if Providers.readiness_reason(payment_method: method)

        scope.where(is_default: true).where.not(id: method.id).update_all(is_default: false)
        method.is_default = true
      end

      def offered?(method)
        AvailableProviders.call(customer: method.customer, currency: method.payments_subscription.currency)
          .any? { |option| option[:key] == method.provider }
      end

      def validate_mandate!(method, mandate)
        unless mandate && mandate.customer_id == Collector::PLATFORM_OWNER_CUSTOMER_ID && mandate.billing_owned? &&
          mandate.provider == method.provider && mandate.external_ref == "billing-pm-#{method.customer_id}-#{method.provider}-#{method.id}" &&
          method.merchant_account && method.merchant_account.customer_id == mandate.customer_id && method.merchant_account.provider == method.provider
          raise Payments::Errors::TenantMismatch, "billing mandate identity mismatch"
        end
      end
    end
  end
end
