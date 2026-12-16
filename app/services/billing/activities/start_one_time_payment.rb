# frozen_string_literal: true

require "ostruct"

module Billing
  module Activities
    # Starts an administrator's one-time payment for an open invoice through a
    # platform payment provider (QR / H5 / card), replacing any earlier one-time
    # attempt made with another provider.
    class StartOneTimePayment
      def self.call(...) = new(...).call

      def initialize(invoice:, provider:, request: nil, openid: nil, at: Time.current, actor: nil, authorize_renewal: false)
        @invoice = invoice
        @provider = provider.to_s.strip
        @request = request || OpenStruct.new(user_agent: "", remote_ip: nil)
        @openid = openid
        @at = at
        @actor = actor
        @authorize_renewal = authorize_renewal
      end

      def call
        raise ArgumentError, "one-time payment must run after domain commit" if Invoice.connection.transaction_open?

        form = Contracts::OneTimePayment.new(OpenStruct.new)
        unless form.validate(provider: provider, invoice_id: invoice&.id, openid: @openid)
          return Billing::Result.invalid(:validation_failed, form: form, invoice: invoice)
        end
        rejection = payability_result || provider_rejection(form) || renewal_rejection(form)
        return rejection if rejection

        resume_or_replace_existing || prepare_attempt || submit
      rescue ActiveRecord::RecordNotUnique
        Billing::Result.new(status: :conflict, invoice: invoice.reload, reason: :concurrent_collection)
      rescue Payments::Errors::ApiError => error
        Payments::Activities::AttemptSafety.definitive_rejection?(error) ? charge_rejected(error) : unresolved_charge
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

        blocked(:request_expired) if Collector.request_expired?(invoice, at)
      end

      def provider_rejection(form)
        return if OneTimeProviders.call(currency: invoice.currency).any? { |entry| entry[:key] == provider }

        reject(form, :provider_unavailable)
      end

      def renewal_rejection(form)
        return unless @authorize_renewal
        return reject(form, :authorize_renewal_unavailable) unless Providers.adapter_class(provider)&.setup_kind == :pay_and_sign
        return reject(form, :admin_required) unless PaymentAuthorization.authorizer?(@actor, invoice.customer_id)

        available = AvailableProviders.call(customer: invoice.customer, currency: invoice.currency, interval: invoice.renewal_interval)
        reject(form, :provider_unavailable) unless available.any? { |entry| entry[:key] == provider }
      end

      def reject(form, reason)
        form.errors.add(:provider, I18n.t("admin_settings.flash.billing.reasons.#{reason}"))
        Billing::Result.invalid(reason, form: form, invoice: invoice)
      end

      # Returns a Result when an earlier attempt decides the outcome, else nil
      # once any earlier one-time attempt is closed and retired.
      def resume_or_replace_existing
        if Collector.platform_payments(invoice).where(status: "succeeded").where.not(id: invoice.payment_id).exists?
          reconciled = Collector.reconcile(invoice, at: at)
          return reconciled if invoice.reload.paid? || reconciled.status == :blocked
        end
        return conflict if invoice.collection_attempts.inflight.off_session.exists?

        existing = invoice.collection_attempts.inflight.one_time.order(:ordinal).last
        replace_existing(existing) if existing
      end

      def replace_existing(existing)
        if (retired = Collector.retire_unissued_checkout(existing, at: at))
          return retired if invoice.reload.paid? || retired.status == :blocked

          return
        end
        return conflict unless existing.state == "pending"

        payment = existing.payment
        resumed = resume_checkout(existing, payment)
        return resumed if resumed

        if payment&.status == "pending"
          resolved = query_existing(payment) || close_existing(payment)
          return resolved if resolved

          payment.mark_closed!
        end
        retire_switched(existing)
      end

      # The same provider's live checkout is returned instead of charging again.
      def resume_checkout(existing, payment)
        return unless payment&.provider == provider && payment.status == "pending" &&
                      !Payments::Activities::AttemptSafety.expired?(payment, provider: provider)

        action = OneTimePaymentAction.for(invoice: invoice.reload)
        Billing::Result.new(status: :action_required, invoice: invoice, record: existing, action: action) if action
      end

      def retire_switched(existing)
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
          payability_result || (conflict if Collector.unresolved?(invoice)) || create_attempt
        end
        return prepared if prepared.is_a?(Billing::Result)

        @order, @payment, @attempt = prepared
        @renewal_method = renewal_method_for(@payment)
        nil
      end

      # Runs under the invoice lock. Returns [order, payment, attempt], or a
      # Result when the renewal authorization cannot be prepared.
      def create_attempt
        if @authorize_renewal
          renewal = prepare_renewal_authorization
          return Billing::Result.invalid(:authorize_renewal_unavailable, invoice: invoice) if renewal.status == :invalid

          renewal_method = renewal.payment_method
        end
        account = Payments::CredentialResolver.call(customer: Providers.platform, provider: provider)
        order = Collector.platform_order!(invoice)
        order.update!(status: "pending") if %w[failed closed].include?(order.status)
        key = Payments::OutTradeNo.generate(prefix: "bi", customer_id: invoice.customer_id)
        payment = Payments::Payment.create!(
          customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID, payment_order: order, provider: provider,
          flow: Payments::FlowSelector.call(request: @request, provider: provider).to_s, out_trade_no: key, amount: order.amount
        )
        pin_attempt_context!(order, payment, account, renewal_method)
        attempt = invoice.collection_attempts.create!(
          customer_id: invoice.customer_id, ordinal: Collector.next_ordinal(invoice),
          request_key: key, payment: payment, billing_payment_method_id: nil, merchant_account_id: account.id,
          state: "prepared", reconcile_at: at + Collector::RECONCILE_DELAY
        )
        invoice.update!(collection_state: "pending", collection_claimed_at: at)
        [order, payment, attempt]
      end

      def prepare_renewal_authorization
        PrepareRenewalAuthorization.call(
          customer: invoice.customer, actor: @actor, provider: provider, request_key: SecureRandom.uuid,
          currency: invoice.currency, cycle: invoice.renewal_interval, subscription: invoice.subscription
        )
      end

      def pin_attempt_context!(order, payment, account, renewal_method)
        attributes = { billing_invoice_id: invoice.id, billing_one_time: true, openid: @openid, save_card: false,
                       client_ip: Payments::ClientIp.from(@request) }
        if renewal_method
          attributes[:billing_renewal_method_id] = renewal_method.id
          attributes[:request_serial] = Time.current.to_i * 1000 + SecureRandom.random_number(1000)
        end
        context = Payments::Activities::PrepareAttempt.call(
          customer: Providers.platform, order: order, payment: payment,
          operation: renewal_method ? "sign_with_payment" : "charge", attributes: attributes
        )
        return if context["merchant_account_id"] == account.id

        raise Payments::Errors::CredentialsMissing, "pinned billing account differs from prepared payment"
      end

      # The attempt stays one-time (no billing_payment_method_id) so confirmation
      # and failure handling follow the one-time path; the contract being signed
      # is carried in the payment's attempt context only.
      def renewal_method_for(payment)
        id = payment.attempt_context["billing_renewal_method_id"]
        return unless id

        Billing::PaymentMethod.unscoped_by_tenant.find_by!(id: id, customer_id: invoice.customer_id)
      end

      def submit
        Collector.claim_submission!(@attempt, at)
        response = submit_to_provider
        @payment.mark_submitted!(response[:psp_transaction_id], response[:prepay_payload])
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

      def submit_to_provider
        if @renewal_method
          Payments::Gateway.sign_with_payment(customer: Providers.platform, order: @order, payment: @payment,
            subscription: @renewal_method.payments_subscription, flow: @payment.flow.to_sym,
            merchant_account: @renewal_method.merchant_account)
        else
          Payments::Gateway.charge(customer: Providers.platform, order: @order, payment: @payment,
                                   flow: @payment.flow.to_sym, openid: @openid)
        end
      end

      def charge_rejected(error)
        code = Providers.failure_code(error)
        @payment&.mark_failed!(reason: code)
        Collector.complete(@attempt, { status: :failed, failure_code: code }, at: at) if @attempt
        Billing::Result.new(status: :invalid, invoice: invoice.reload, reason: :one_time_charge_failed)
      end

      # The PSP may have accepted the charge; reconciliation decides.
      def unresolved_charge
        return Billing::Result.new(status: :invalid, invoice: invoice, reason: :provider_unavailable) unless @attempt

        Collector.complete(@attempt, { status: :unknown }, at: at)
        Billing::Result.new(status: :pending, invoice: invoice.reload, reason: :in_flight)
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
