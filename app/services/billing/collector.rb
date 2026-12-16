# frozen_string_literal: true

module Billing
  # Owns the committed billing/payment attempt pair. No provider write runs in
  # the preparation or outcome transaction; an uncertain write remains live.
  module Collector
    PLATFORM_OWNER_CUSTOMER_ID = Authentication::User::PLATFORM_CUSTOMER_ID
    RECONCILE_DELAY = 15.minutes

    class << self
      def with_invoice(invoice)
        subscription = Billing::Subscription.unscoped_by_tenant.find(invoice.billing_subscription_id)
        Billing::Result.transaction(subscription) do
          subscription.lock!
          invoice.lock!
          raise Payments::Errors::TenantMismatch, "invoice subscription mismatch" unless invoice.customer_id == subscription.customer_id
          Current.set(customer: invoice.customer) { yield }
        end
      end

      def collect(invoice, trigger: :initial, at: Time.current)
        raise ArgumentError, "invalid collection trigger" unless %i[initial retry recovery reconcile].include?(trigger.to_sym)
        return reconcile(invoice, at: at) if trigger.to_sym == :reconcile
        # Local zero/manual transitions do not perform provider HTTP. A's
        # after-commit callback can also run under a nonjoinable fixture root;
        # the gateway branch alone must refuse a caller-owned transaction.
        provider_allowed = !Invoice.connection.transaction_open?
        prepared = prepare(invoice, trigger.to_sym, at, provider_allowed: provider_allowed)
        return prepared if prepared.is_a?(Billing::Result)
        submit(prepared, at: at)
      rescue ActiveRecord::RecordNotUnique
        invoice.reload
        result(invoice, :pending, :concurrent_collection)
      end

      def unresolved?(invoice)
        invoice.collection_attempts.inflight.exists? || platform_payments(invoice).where(status: %w[created pending succeeded]).where.not(id: invoice.payment_id).exists?
      end

      def platform_payments(invoice)
        orders = Payments::Order.unscoped_by_tenant.where(customer_id: PLATFORM_OWNER_CUSTOMER_ID, external_ref: Payments::Order.billing_invoice_ref(invoice.id))
        Payments::Payment.unscoped_by_tenant.where(customer_id: PLATFORM_OWNER_CUSTOMER_ID, payment_order_id: orders.select(:id))
      end

      # The invoice's single platform order, whose financial identity never changes.
      def platform_order!(invoice)
        amount = BigDecimal(invoice.total_cents.to_s) / 100
        order = Payments::Order.unscoped_by_tenant.find_or_create_by!(customer_id: PLATFORM_OWNER_CUSTOMER_ID, external_ref: Payments::Order.billing_invoice_ref(invoice.id)) do |row|
          row.amount = amount
          row.currency = invoice.currency
          row.subject = invoice.terms_snapshot.fetch("name")
        end
        raise Payments::Errors::OrderInFlight, "billing order financial identity mismatch" unless order.amount == amount && order.currency == invoice.currency
        order
      end

      def next_ordinal(invoice) = invoice.collection_attempts.maximum(:ordinal).to_i + 1

      # Moves a prepared attempt to submitting; false when another worker won.
      def claim_submission!(attempt, at)
        CollectionAttempt.where(id: attempt.id, state: "prepared")
          .update_all(state: "submitting", submitted_at: at, claimed_at: at, reconcile_at: at + RECONCILE_DELAY) == 1
      end

      def request_expired?(invoice, at) = at > invoice.collection_deadline || %w[cancelled expired].include?(invoice.subscription.status)

      def result(invoice, status, reason = nil)
        Billing::Result.new(status: status, invoice: invoice, subscription: invoice.subscription.reload, reason: reason)
      end

      def restore_invoice_state_after_one_time_failure!(invoice)
        return if invoice.paid? || invoice.void?

        state = if invoice.effective_collection_mode == "manual"
          "manual"
        elsif invoice.uncollectible?
          "exhausted"
        elsif invoice.next_attempt_at.present?
          "retry_wait"
        elsif invoice.failure_code.present?
          "blocked"
        else
          "ready"
        end
        invoice.update!(collection_claimed_at: nil, collection_state: state)
      end

      # Returns nil while the attempt may still reach or have charged the buyer.
      def retire_unissued_checkout(attempt, at: Time.current)
        return unless attempt.unissued_checkout?

        complete(attempt, { status: :failed, failure_code: "checkout_not_issued" }, at: at)
      end

      def reconcile(invoice, at: Time.current)
        raise ArgumentError, "reconciliation must run after domain commit" if Invoice.connection.transaction_open?
        # A Payments webhook can commit success before the billing projection.
        platform_payments(invoice).where(status: "succeeded").order(:id).to_a.each do |payment|
          settlement = Activities::MarkInvoicePaid.call(invoice: invoice, payment: payment, source: :gateway, paid_at: payment.paid_at || at)
          return result(invoice, :blocked, settlement.reason) if settlement.status == :invalid
        end
        attempt = invoice.collection_attempts.inflight.order(:ordinal).last
        return result(invoice.reload, invoice.paid? ? :succeeded : :skipped, :no_inflight_attempt) unless attempt
        return abandon_prepared_checkout(invoice, attempt, at) if attempt.one_time? && attempt.state == "prepared"
        retired = retire_unissued_checkout(attempt, at: at)
        return retired if retired
        return submit(attempt, at: at) if attempt.state == "prepared"
        return result(invoice, :pending, :claimed) unless claim_reconciliation!(attempt, at)
        complete(attempt, observed_outcome(attempt), at: at)
      rescue Payments::Errors::TransportError, Payments::Errors::CredentialsMissing => error
        unknown(attempt, error.class.name.demodulize.underscore, at)
      rescue Payments::Errors::ApiError => error
        if Providers.not_found?(error, attempt&.payment&.provider, attempt: attempt)
          complete(attempt, { status: :failed, failure_code: "provider_not_found" }, at: at)
        else
          unknown(attempt, "query_unavailable", at)
        end
      end

      def complete(attempt, outcome, at: Time.current)
        payment = attempt.payment.reload
        status = outcome.fetch(:status, :unknown).to_sym
        payload = outcome[:raw].is_a?(Hash) ? outcome[:raw] : {}
        # Persist provider identity for pending/SCA as well as final responses.
        if outcome[:psp_transaction_id].present? && payment.status != "succeeded"
          payment.update!(psp_transaction_id: outcome[:psp_transaction_id])
        end
        case status
        when :succeeded then complete_succeeded(attempt, payment, outcome, payload, at)
        when :failed, :closed then complete_failed(attempt, payment, outcome[:failure_code].presence || status.to_s, payload, at)
        else complete_in_flight(attempt, payment, status, outcome, at)
        end
      end

      private

      def prepare(invoice, trigger, at, provider_allowed:)
        with_invoice(invoice) do
          settled = local_disposition(invoice, at)
          next settled if settled
          raise ArgumentError, "collection must run after domain commit" unless provider_allowed
          next result(invoice, :skipped, :not_due) unless due?(invoice, trigger, at)

          method = PaymentMethod.unscoped_by_tenant.where(customer_id: invoice.customer_id).default_method.first
          blocked = block_unready_method(invoice, method)
          next blocked if blocked

          prepare_off_session_attempt(invoice, method, at)
        end
      end

      # A Result when the invoice settles or stops without a provider write.
      def local_disposition(invoice, at)
        return result(invoice, :skipped, invoice.status.to_sym) if invoice.paid? || invoice.void? || invoice.draft?
        identity_reason = Providers.invoice_identity_reason(invoice)
        if identity_reason
          invoice.update!(collection_state: "blocked", failure_code: identity_reason, next_attempt_at: nil)
          return result(invoice, :blocked, identity_reason)
        end
        return result(invoice, :pending, :in_flight) if unresolved?(invoice)
        if request_expired?(invoice, at)
          invoice.update!(collection_state: "stopped", next_attempt_at: nil)
          return result(invoice, :blocked, :request_expired)
        end
        if invoice.total_cents.zero?
          Activities::MarkInvoicePaid.call(invoice: invoice, source: :zero)
          return result(invoice, :succeeded)
        end
        return unless invoice.effective_collection_mode == "manual"

        invoice.update!(collection_state: "manual", next_attempt_at: nil)
        result(invoice, :pending_manual)
      end

      def due?(invoice, trigger, at)
        return trigger == :recovery if invoice.purchase_checkout?

        case trigger
        when :initial then invoice.open? && invoice.collection_state == "ready" && invoice.attempt_count.zero?
        when :retry then invoice.open? && invoice.collection_state == "retry_wait" && invoice.next_attempt_at && invoice.next_attempt_at <= at
        when :recovery then %w[open uncollectible].include?(invoice.status)
        end
      end

      def block_unready_method(invoice, method)
        reason = Providers.readiness_reason(payment_method: method, invoice: invoice)
        return unless reason

        changed = invoice.collection_state != "blocked" || invoice.failure_code != reason.to_s
        invoice.update!(collection_state: "blocked", failure_code: reason, next_attempt_at: nil)
        Notifier.collection_blocked(invoice, reason) if changed
        result(invoice, :blocked, reason)
      end

      def prepare_off_session_attempt(invoice, method, at)
        # SQLite write boundary before inserting the unique live attempt.
        Invoice.where(id: invoice.id).update_all(collection_claimed_at: at)
        ordinal = next_ordinal(invoice)
        key = "billing-invoice-#{invoice.id}-#{ordinal}"
        order = platform_order!(invoice)
        payment = Payments::Payment.create!(customer_id: PLATFORM_OWNER_CUSTOMER_ID, payment_order: order,
          provider: method.provider, flow: Providers.collection_flow(method), out_trade_no: key, amount: order.amount)
        context = Payments::Activities::PrepareAttempt.call(customer: Providers.platform, order: order, payment: payment,
          operation: Providers.collection_operation(method), attributes: { billing_invoice_id: invoice.id, billing_payment_method_id: method.id })
        raise Payments::Errors::CredentialsMissing, "pinned billing account differs from prepared payment" unless context["merchant_account_id"] == method.merchant_account_id
        attempt = invoice.collection_attempts.create!(customer_id: invoice.customer_id, ordinal: ordinal, request_key: key,
          payment: payment, payment_method: method, merchant_account_id: method.merchant_account_id, state: "prepared", reconcile_at: at)
        invoice.update!(collection_state: "pending", collection_claimed_at: at, next_attempt_at: nil, failure_code: nil)
        attempt
      end

      def submit(attempt, at:)
        invoice = attempt.invoice
        claimed = with_invoice(invoice) { claim_prepared(attempt, invoice, at) }
        return result(invoice, :blocked, :not_submitted) unless claimed
        complete(attempt, Providers.charge(attempt: attempt), at: at)
      rescue Payments::Errors::TransportError
        unknown(attempt, "transport_unknown", at)
      rescue Payments::Errors::ApiError => error
        if Payments::Activities::AttemptSafety.definitive_rejection?(error)
          complete(attempt, { status: :failed, failure_code: Providers.failure_code(error) }, at: at)
        else
          unknown(attempt, "api_outcome_unknown", at)
        end
      rescue Payments::Errors::CredentialsMissing
        unknown(attempt, "credentials_unavailable", at)
      end

      # Runs under the invoice lock; a prepared attempt that may no longer
      # charge is closed instead of submitted.
      def claim_prepared(attempt, invoice, at)
        attempt.reload
        return false unless attempt.state == "prepared"
        reason = Providers.readiness_reason(payment_method: attempt.payment_method.reload, invoice: invoice)
        if reason || invoice.paid? || invoice.void? || request_expired?(invoice, at)
          attempt.update!(state: "failed", completed_at: at, failure_code: "not_submitted", reconcile_at: nil)
          attempt.payment.mark_closed!
          invoice.update!(collection_state: "blocked", failure_code: reason || "request_expired", collection_claimed_at: nil) unless invoice.paid? || invoice.void?
          return false
        end
        claim_submission!(attempt, at)
      end

      def abandon_prepared_checkout(invoice, attempt, at)
        return result(invoice, :pending, :claimed) if attempt.created_at > at - RECONCILE_DELAY

        with_invoice(invoice) do
          attempt.reload
          if attempt.state == "prepared"
            attempt.payment&.mark_closed!
            attempt.update!(state: "failed", failure_code: "abandoned", completed_at: at, claimed_at: nil, reconcile_at: nil)
            restore_invoice_state_after_one_time_failure!(invoice)
          end
          result(invoice.reload, :skipped, :abandoned)
        end
      end

      def claim_reconciliation!(attempt, at)
        return false if attempt.claimed_at && attempt.claimed_at > at - RECONCILE_DELAY

        CollectionAttempt.where(id: attempt.id, state: CollectionAttempt::INFLIGHT_STATES)
          .where("claimed_at IS NULL OR claimed_at <= ?", at - RECONCILE_DELAY).update_all(claimed_at: at) == 1
      end

      def observed_outcome(attempt)
        payment = attempt.payment.reload
        if payment.status == "succeeded"
          { status: :succeeded, psp_transaction_id: payment.psp_transaction_id, settled_at: payment.paid_at }
        elsif %w[failed closed].include?(payment.status)
          { status: :failed, failure_code: payment.status }
        else
          Providers.query(attempt: attempt)
        end
      end

      def complete_succeeded(attempt, payment, outcome, payload, at)
        Providers.validate_capture!(payment: payment, outcome: outcome)
        payment.mark_succeeded!(psp_id: outcome[:psp_transaction_id] || payment.psp_transaction_id,
          at: outcome[:settled_at] || at, notify: payload)
        with_invoice(attempt.invoice) do
          attempt.reload.update!(state: "succeeded", completed_at: payment.paid_at, claimed_at: nil, reconcile_at: nil)
        end
        settled = Activities::MarkInvoicePaid.call(invoice: attempt.invoice, payment: payment, source: :gateway, paid_at: payment.paid_at)
        result(attempt.invoice, settled.status == :invalid ? :blocked : :succeeded, settled.reason)
      end

      def complete_failed(attempt, payment, code, payload, at)
        payment.mark_failed!(reason: code, notify: payload)
        # A verified webhook outranks a simultaneous pessimistic response.
        return complete_verified(attempt, payment, at) if payment.reload.status == "succeeded"
        definitive_failure(attempt, code, at)
      end

      def complete_in_flight(attempt, payment, status, outcome, at)
        state = in_flight_state(attempt, status)
        payment.with_lock do
          unless Payments::Payment::TERMINAL_STATUSES.include?(payment.status)
            payment.update!(status: "pending", prepay_payload: payment.prepay_payload.merge(
              "requires_action" => state == "requires_action",
              "client_secret" => outcome[:client_secret] || payment.prepay_payload["client_secret"]))
          end
        end
        return complete_verified(attempt, payment, at) if payment.reload.status == "succeeded"
        with_invoice(attempt.invoice) do
          attempt.reload
          unless %w[succeeded failed].include?(attempt.state)
            attempt.update!(state: state, claimed_at: nil, reconcile_at: at + RECONCILE_DELAY)
            attempt.invoice.update!(collection_state: state == "requires_action" ? state : "pending", collection_claimed_at: nil) unless attempt.invoice.paid? || attempt.invoice.void?
          end
        end
        result(attempt.invoice, state == "requires_action" ? :requires_action : :pending)
      end

      def complete_verified(attempt, payment, at) = complete(attempt, { status: :succeeded, settled_at: payment.paid_at }, at: at)

      def in_flight_state(attempt, status)
        if status == :requires_action || (status == :unknown && attempt.state == "requires_action")
          "requires_action"
        else
          status == :pending ? "pending" : "unknown"
        end
      end

      def unknown(attempt, code, at)
        raise Payments::Errors::TransportError, code unless attempt
        complete(attempt, { status: :unknown }, at: at).tap do
          CollectionAttempt.where(id: attempt.id, state: "unknown").update_all(failure_code: code)
        end
      end

      def definitive_failure(attempt, code, at)
        with_invoice(attempt.invoice) do
          attempt.reload
          invoice = attempt.invoice
          next result(invoice, invoice.paid? ? :succeeded : :skipped) if %w[failed succeeded].include?(attempt.state)

          attempt.update!(state: "failed", failure_code: code, completed_at: at, claimed_at: nil, reconcile_at: nil)
          attempt.one_time? ? one_time_failed(invoice, code) : schedule_dunning(invoice, attempt, code, at)
        end
      end

      # A one-time attempt never counts toward dunning.
      def one_time_failed(invoice, code)
        restore_invoice_state_after_one_time_failure!(invoice)
        result(invoice.reload, invoice.paid? ? :succeeded : :failed, code.to_sym)
      end

      def schedule_dunning(invoice, attempt, code, at)
        count = invoice.attempt_count + 1
        first = invoice.first_failed_at || at
        if invoice.paid? || invoice.void?
          invoice.update!(attempt_count: count, first_failed_at: first)
          return result(invoice, invoice.paid? ? :succeeded : :skipped)
        end
        offsets = invoice.terms_snapshot.fetch("dunning_schedule").map { |day| Integer(day) }
        # One submission per pass: skipped past offsets are not catch-up charges.
        next_at = offsets.drop(count - 1).map { |day| first + day.days }.find { |date| date > at }
        exhausted = next_at.nil?
        invoice.update!(attempt_count: count, first_failed_at: first, failure_code: code, collection_claimed_at: nil,
          next_attempt_at: next_at, collection_state: exhausted ? "exhausted" : "retry_wait", status: exhausted ? "uncollectible" : "open")
        Notifier.payment_failed(invoice, attempt: attempt)
        Notifier.collection_exhausted(invoice) if exhausted
        result(invoice, exhausted ? :exhausted : :retry_scheduled, code.to_sym)
      end
    end
  end
end
