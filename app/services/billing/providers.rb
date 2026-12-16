# frozen_string_literal: true

module Billing
  module Providers
    SUPPORTED_CURRENCIES = %w[USD CNY].freeze

    REGISTRY = {
      "stripe" => Stripe,
      "alipay" => Alipay,
      "paypal" => Paypal,
      "wechat_pay" => WechatPay
    }.freeze

    class << self
      def supported?(provider) = REGISTRY.key?(provider.to_s)

      def adapter_class(provider) = REGISTRY[provider.to_s]

      def for(payment_method)
        klass = adapter_class(payment_method.provider)
        raise ArgumentError, "unsupported billing provider" unless klass

        klass.new(payment_method)
      end

      def platform = Customer.find(Collector::PLATFORM_OWNER_CUSTOMER_ID)

      # Gateways the platform account can collect +currency+ with right now.
      def platform_gateways(currency)
        return [] unless SUPPORTED_CURRENCIES.include?(currency.to_s.upcase)

        platform = Customer.find_by(id: Collector::PLATFORM_OWNER_CUSTOMER_ID)
        platform ? Payments::EligibleGateways.for(platform, currency: currency) : []
      end

      def descriptor(gateway, **extra)
        key = gateway.key.to_s
        { key: key, label_key: "comp_payments.gateways.#{key}.name", **extra,
          supported_currencies: gateway.supported_currencies.map(&:upcase) }
      end

      def readiness_reason(payment_method:, invoice: nil)
        identity_reason = invoice_identity_reason(invoice) if invoice
        return identity_reason if identity_reason
        return :no_payment_method unless payment_method
        return :method_inactive unless payment_method.active? && payment_method.removed_at.nil?
        account = payment_method.merchant_account
        mandate = payment_method.payments_subscription
        adapter = adapter_class(payment_method.provider)
        return :account_mismatch unless adapter && account_bound?(payment_method, account, mandate)
        return :mandate_inactive unless mandate_live?(mandate, account)
        subscription = invoice&.subscription || Entitlements.current_subscription(customer: payment_method.customer)
        currency = invoice&.currency || subscription&.currency || CurrencyResolver.for_customer(payment_method.customer)
        interval = invoice&.terms_snapshot&.fetch("interval") || subscription&.interval || "monthly"
        return :currency_mismatch unless mandate.currency.upcase == currency && adapter.available?(currency: currency, interval: "monthly")
        return :reauthorization_required if !adapter.available?(currency: currency, interval: interval) ||
          (adapter.kind == :agreement && (interval != "monthly" || mandate.cycle != "monthly"))
        options = { customer: payment_method.customer, currency: currency }
        options[:interval] = interval if invoice
        available = AvailableProviders.call(**options).any? { |entry| entry[:key] == payment_method.provider }
        return :provider_unavailable unless available && account.mode == Payments::CredentialResolver.default_mode && account.configured?
        adapter.new(payment_method).readiness_reason(mandate: mandate, invoice: invoice, interval: interval)
      end

      def invoice_identity_reason(invoice)
        subscription = invoice.subscription
        return :tenant_mismatch unless subscription.customer_id == invoice.customer_id
        return :currency_mismatch unless invoice.currency == subscription.currency && invoice.terms_snapshot["currency"] == invoice.currency
        nil
      end

      def charge(attempt:)
        if invoice_identity_reason(attempt.invoice.reload)
          raise Payments::Errors::TenantMismatch, "billing invoice identity mismatch before capture"
        end
        payment = attempt.payment
        outcome = Payments::Gateway.charge_subscription(customer: platform, subscription: attempt.payment_method.payments_subscription,
          payment: payment, merchant_account: attempt.merchant_account)
        outcome = outcome.symbolize_keys
        # Alipay trade.pay code=10000 establishes success; unknown statuses from
        # other adapters never silently become a successful capture.
        klass = adapter_class(payment.provider)
        outcome[:status] ||= klass ? klass.default_charge_status : :unknown
        if outcome[:status] == :succeeded
          payment.update!(psp_transaction_id: outcome[:psp_transaction_id]) if outcome[:psp_transaction_id]
          begin
            outcome = query(attempt: attempt)
          rescue Payments::Errors::ApiError
            # A query failure AFTER capture acceptance is not a decline.
            raise Payments::Errors::TransportError, "capture accepted; query evidence unavailable"
          end
        end
        outcome
      end

      def query(attempt:)
        payment = attempt.payment
        account = attempt.merchant_account
        unless payment.customer_id == account.customer_id && payment.provider == account.provider &&
            payment.attempt_context["merchant_account_id"] == account.id && payment.attempt_context["provider"] == account.provider
          raise Payments::Errors::TenantMismatch, "billing attempt merchant account binding changed"
        end
        outcome = Payments::Gateway.query(customer: platform, payment: payment, merchant_account: account)
        # The same committed payment/key/amount is reused, never a new attempt.
        replayable?(attempt, outcome) ? charge(attempt: attempt) : outcome
      end

      def validate_capture!(payment:, outcome:)
        return if payment.status == "succeeded" # Already verified by Payments.
        unless outcome[:amount].present? && outcome[:currency].to_s.upcase == payment.payment_order.currency &&
          Payments::Money.new(outcome[:amount], outcome[:currency]).smallest_unit == Payments::Money.new(payment.amount, payment.payment_order.currency).smallest_unit && outcome[:settled_at].present?
          raise Payments::Errors::TransportError, "billing capture evidence is incomplete or mismatched"
        end
      end

      def not_found?(error, provider, attempt: nil)
        return false unless Payments::Activities::AttemptSafety.definitive_rejection?(error)
        if attempt
          context = attempt.payment.attempt_context
          account = attempt.merchant_account
          return false unless context["merchant_id"] == account.merchant_id && context["mode"] == account.mode
        end
        payload = error.payload.is_a?(Hash) ? error.payload : {}
        klass = adapter_class(provider)
        return false unless klass

        klass.not_found?(payload, error)
      end

      def failure_code(error)
        payload = error.payload.is_a?(Hash) ? error.payload : {}
        code = payload.dig("error", "decline_code") || payload.dig("error", "code") || payload["sub_code"] ||
          payload["err_code"] || payload["name"] || error.code
        code.to_s.presence || "provider_rejected"
      end

      def collection_flow(payment_method)
        adapter_class(payment_method.provider)&.kind == :token ? "card" : "jsapi"
      end

      def collection_operation(payment_method)
        adapter_class(payment_method.provider)&.kind == :agreement ? "charge_subscription" : "billing_collection"
      end

      private

      def account_bound?(payment_method, account, mandate)
        return false unless account && account.customer_id == Collector::PLATFORM_OWNER_CUSTOMER_ID && account.provider == payment_method.provider
        return false if payment_method.failure_code == "historical_authorization_review"

        context = mandate&.metadata&.fetch("billing_authorization_context", {}) || {}
        context.blank? || (context["merchant_account_id"] == account.id && context["provider"] == account.provider &&
          context["merchant_id"] == account.merchant_id && context["mode"] == account.mode)
      end

      def mandate_live?(mandate, account)
        mandate && mandate.status == "active" && mandate.billing_owned? && mandate.customer_id == account.customer_id &&
          mandate.provider == account.provider && mandate.next_charge_at.nil?
      end

      # Replay only within the gateway's idempotency retention window.
      def replayable?(attempt, outcome)
        payment = attempt.payment
        account = attempt.merchant_account
        window = Payments::Gateways.for(payment.provider).idempotency_window
        outcome[:status] == :unknown && payment.psp_transaction_id.blank? && window &&
          attempt.submitted_at && attempt.submitted_at > window.ago && Time.current < attempt.invoice.collection_deadline &&
          !attempt.invoice.paid? && !attempt.invoice.void? &&
          payment.attempt_context["merchant_id"] == account.merchant_id && payment.attempt_context["mode"] == account.mode &&
          attempt.payment_method.present? &&
          readiness_reason(payment_method: attempt.payment_method.reload, invoice: attempt.invoice).nil?
      end
    end
  end
end
