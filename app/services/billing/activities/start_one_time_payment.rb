# frozen_string_literal: true

require "ostruct"

module Billing
  module Activities
    # Starts an administrator's one-time payment for an open invoice through a
    # platform payment provider (QR / H5 / card), replacing any earlier one-time
    # attempt made with another provider.
    class StartOneTimePayment
      def self.call(...) = new(...).call

      def initialize(invoice:, provider:, request: nil, openid: nil, at: Time.current)
        @invoice = invoice
        @provider = provider.to_s.strip
        @request = request || OpenStruct.new(user_agent: "", remote_ip: nil)
        @openid = openid
        @at = at
      end

      def call
        raise ArgumentError, "one-time payment must run after domain commit" if Invoice.connection.transaction_open?

        form = Contracts::OneTimePayment.new(OpenStruct.new)
        unless form.validate(provider: provider, invoice_id: invoice&.id, openid: @openid)
          return Billing::Result.invalid(:validation_failed, form: form, errors: form.errors.messages, invoice: invoice)
        end
        if (blocked = payability_result)
          return blocked
        end
        unless OneTimeProviders.call(currency: invoice.currency).any? { |entry| entry[:key] == provider }
          form.errors.add(:provider, I18n.t("admin_settings.flash.billing.reasons.provider_unavailable"))
          return Billing::Result.invalid(:provider_unavailable, form: form, errors: form.errors.messages, invoice: invoice)
        end

        resolved = resume_or_replace_existing
        return resolved if resolved

        prepare_attempt || submit
      rescue ActiveRecord::RecordNotUnique
        Billing::Result.new(status: :conflict, invoice: invoice.reload, reason: :concurrent_collection)
      rescue Payments::Errors::ApiError => error
        if Payments::Activities::AttemptSafety.definitive_rejection?(error)
          @payment&.mark_failed!(reason: Providers.failure_code(error))
          Collector.complete(@attempt, { status: :failed, failure_code: Providers.failure_code(error) }, at: at) if @attempt
          Billing::Result.new(status: :invalid, invoice: invoice.reload, reason: :one_time_charge_failed)
        else
          unresolved_charge
        end
      rescue Payments::Errors::TransportError, Payments::Errors::CredentialsMissing
        unresolved_charge
      end

      private

      attr_reader :invoice, :provider, :at

      # Checked before and again under the invoice lock.
      def payability_result
        return succeeded if invoice.paid?
        return blocked(:invoice_not_payable) if invoice.void? || invoice.draft? || !invoice.total_cents.positive?

        identity_reason = Providers.invoice_identity_reason(invoice)
        return blocked(identity_reason) if identity_reason

        blocked(:request_expired) if at > invoice.collection_deadline || %w[cancelled expired].include?(invoice.subscription.status)
      end

      def submit
        CollectionAttempt.where(id: @attempt.id, state: "prepared").update_all(
          state: "submitting", submitted_at: at, claimed_at: at, reconcile_at: at + Collector::RECONCILE_DELAY
        )
        result = Payments::Gateway.charge(customer: Providers.platform, order: @order, payment: @payment,
                                          flow: @payment.flow.to_sym, openid: @openid)
        @payment.mark_submitted!(result[:psp_transaction_id], result[:prepay_payload])
        Collector.with_invoice(invoice) do
          @attempt.reload
          unless %w[succeeded failed].include?(@attempt.state)
            @attempt.update!(state: "pending", claimed_at: nil, reconcile_at: at + Collector::RECONCILE_DELAY)
          end
        end
        if @payment.reload.status == "succeeded"
          MarkInvoicePaid.call(invoice: invoice, payment: @payment, source: :gateway)
          return succeeded(reload: true)
        end
        Billing::Result.new(status: :action_required, invoice: invoice, record: @attempt.reload,
                            action: OneTimePaymentAction.for(invoice: invoice.reload))
      end

      # The PSP may have accepted the charge; reconciliation decides.
      def unresolved_charge
        return Billing::Result.new(status: :invalid, invoice: invoice, reason: :provider_unavailable) unless @attempt

        Collector.complete(@attempt, { status: :unknown }, at: at)
        Billing::Result.new(status: :pending, invoice: invoice.reload, reason: :in_flight)
      end

      # Returns a Result when an earlier attempt decides the outcome, else nil
      # once any earlier one-time attempt is closed and retired.
      def resume_or_replace_existing
        if Collector.platform_payments(invoice).where(status: "succeeded").where.not(id: invoice.payment_id).exists?
          reconciled = Collector.reconcile(invoice, at: at)
          return reconciled if invoice.reload.paid? || reconciled.status == :blocked
        end
        return conflict if invoice.collection_attempts.inflight.where.not(billing_payment_method_id: nil).exists?

        existing = invoice.collection_attempts.inflight.where(billing_payment_method_id: nil).order(:ordinal).last
        return unless existing
        return conflict unless existing.state == "pending"

        existing_payment = existing.payment
        if existing_payment&.provider == provider && existing_payment.status == "pending" &&
           !Payments::Activities::AttemptSafety.expired?(existing_payment, provider: provider)
          action = OneTimePaymentAction.for(invoice: invoice.reload)
          return Billing::Result.new(status: :action_required, invoice: invoice, record: existing, action: action) if action
        end

        if existing_payment&.status == "pending"
          resolved = query_existing(existing_payment) || close_existing(existing_payment)
          return resolved if resolved

          existing_payment.mark_closed!
        end

        Collector.with_invoice(invoice) do
          existing.reload
          if existing.state == "pending"
            existing.update!(state: "failed", failure_code: "provider_switched", completed_at: at,
                             claimed_at: nil, reconcile_at: nil)
            Collector.restore_invoice_state_after_one_time_failure!(invoice)
          end
        end
        nil
      end

      def query_existing(payment)
        begin
          Payments::Activities::Query.call(customer: Providers.platform, payment: payment)
        rescue Payments::Errors::ApiError
          nil
        rescue Payments::Errors::TransportError
          return conflict
        end
        settle_if_captured(payment)
      end

      def close_existing(payment)
        Payments::Gateway.close(customer: Providers.platform, payment: payment)
        nil
      rescue Payments::Errors::Error => error
        return if missing_remote_trade?(error)

        begin
          Payments::Activities::Query.call(customer: Providers.platform, payment: payment)
        rescue Payments::Errors::Error
          nil
        end
        settle_if_captured(payment) || conflict
      end

      def settle_if_captured(payment)
        return unless payment.reload.status == "succeeded" || invoice.reload.paid?

        MarkInvoicePaid.call(invoice: invoice, payment: payment, source: :gateway) unless invoice.paid?
        succeeded(reload: true)
      end

      def missing_remote_trade?(error)
        return false unless error.is_a?(Payments::Errors::ApiError) && Payments::Activities::AttemptSafety.definitive_rejection?(error)

        payload = error.payload.is_a?(Hash) ? error.payload : {}
        [payload["sub_code"], payload["code"], error.code, error.message].compact.join(" ")
                                                                          .match?(/TRADE_NOT_EXIST|ORDER_NOT_EXIST|RESOURCE_NOT_EXISTS/)
      end

      # Commits the order, payment and collection attempt before any remote
      # write. Returns a Result instead when the invoice is no longer payable.
      def prepare_attempt
        prepared = Collector.with_invoice(invoice) do
          if (blocked = payability_result)
            next blocked
          end
          next conflict if Collector.unresolved?(invoice)

          account = Payments::CredentialResolver.call(customer: Providers.platform, provider: provider)
          amount = BigDecimal(invoice.total_cents.to_s) / 100
          order = Payments::Order.unscoped_by_tenant.find_or_create_by!(
            customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID, external_ref: Payments::Order.billing_invoice_ref(invoice.id)
          ) do |row|
            row.amount = amount
            row.currency = invoice.currency
            row.subject = invoice.terms_snapshot.fetch("name")
          end
          unless order.amount == amount && order.currency == invoice.currency
            raise Payments::Errors::OrderInFlight, "billing order financial identity mismatch"
          end
          order.update!(status: "pending") if %w[failed closed].include?(order.status)

          key = Payments::OutTradeNo.generate(prefix: "bi", customer_id: invoice.customer_id)
          payment = Payments::Payment.create!(
            customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID, payment_order: order, provider: provider,
            flow: Payments::FlowSelector.call(request: @request, provider: provider).to_s, out_trade_no: key, amount: amount
          )
          context = Payments::Activities::PrepareAttempt.call(
            customer: Providers.platform, order: order, payment: payment, operation: "charge",
            attributes: { billing_invoice_id: invoice.id, billing_one_time: true, openid: @openid, save_card: false,
                          client_ip: (@request.remote_ip if @request.respond_to?(:remote_ip)) }
          )
          unless context["merchant_account_id"] == account.id
            raise Payments::Errors::CredentialsMissing, "pinned billing account differs from prepared payment"
          end
          attempt = invoice.collection_attempts.create!(
            customer_id: invoice.customer_id, ordinal: invoice.collection_attempts.maximum(:ordinal).to_i + 1,
            request_key: key, payment: payment, billing_payment_method_id: nil, merchant_account_id: account.id,
            state: "prepared", reconcile_at: at + Collector::RECONCILE_DELAY
          )
          invoice.update!(collection_state: "pending", collection_claimed_at: at)
          [order, payment, attempt]
        end
        return prepared if prepared.is_a?(Billing::Result)

        @order, @payment, @attempt = prepared
        nil
      end

      def succeeded(reload: false)
        invoice.reload if reload
        Billing::Result.new(status: :succeeded, invoice: invoice, subscription: reload ? invoice.subscription.reload : invoice.subscription)
      end

      def blocked(reason) = Billing::Result.new(status: :blocked, invoice: invoice, reason: reason)

      def conflict = Billing::Result.new(status: :conflict, invoice: invoice, reason: :collection_in_flight)
    end
  end
end
