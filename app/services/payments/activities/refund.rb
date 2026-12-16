# frozen_string_literal: true

module Payments
  module Activities
    class Refund
      def self.call(...) = new(...).call

      # Guards against over-refunding: only a captured (succeeded) payment may be
      # refunded, the requested amount must be positive, and the cumulative
      # non-failed refunded total must never exceed the captured amount. Runs
      # inside payment.with_lock, and only when creating a genuinely NEW refund
      # row (an in-flight row being reused is not re-validated — it is already
      # counted in `already` below, and re-checking it against itself would
      # make retrying a ceiling-exhausting refund permanently unreachable), so
      # two concurrent NEW partial refunds cannot each pass the ceiling check
      # and jointly exceed the captured amount.
      def self.validate_refundable!(payment, amount)
        if payment.billing_collection?
          raise Payments::Errors::RefundNotAllowed.new(
            "billing collections are settled from Billing, not the payments module",
            code: :billing_collection
          )
        end
        unless payment.status == "succeeded"
          raise Payments::Errors::RefundNotAllowed.new(
            "payment #{payment.out_trade_no} is not captured (status=#{payment.status})",
            code: :not_captured
          )
        end
        if amount.to_d <= 0
          raise Payments::Errors::RefundNotAllowed.new(
            "refund amount must be positive", code: :non_positive
          )
        end

        already = Payments::Refund
                    .where(payment_id: payment.id, status: Payments::Refund::IN_FLIGHT_STATUSES + ["succeeded"])
                    .sum(:amount)
        return unless already + amount.to_d > payment.amount

        currency  = currency_for(payment)
        remainder = payment.amount - already
        raise Payments::Errors::RefundNotAllowed.new(
          "refund #{amount} exceeds refundable remainder " \
          "#{remainder} for payment #{payment.out_trade_no}",
          code: :exceeds_remainder,
          details: {
            amount:    Payments::Money.format(amount, currency),
            remainder: Payments::Money.format(remainder, currency)
          }
        )
      end

      def self.currency_for(payment) = payment.payment_order&.currency || "CNY"

      # +request_token+ identifies one admin action (the rendered refund form).
      # It derives out_refund_no, so a retried submission finds its own refund
      # in any state and the PSP sees the same idempotency key.
      def initialize(customer:, payment:, amount:, reason: nil, request_token: nil)
        @customer = customer
        @payment = payment
        @amount = amount
        @reason = reason
        @request_token = request_token
      end

      # Two concurrent admin clicks for the same refund would otherwise both
      # find no in-flight row, both create a new Payments::Refund, and both call
      # the PSP — causing a double refund. Serialize find-or-create on a
      # row-level lock on the parent Payment, which is the natural aggregate
      # boundary here.
      def call
        amount = normalized_amount

        # Serialize concurrent requests on the payment row, but ONLY around local
        # bookkeeping — the refund row (and its out_refund_no idempotency key)
        # must be COMMITTED before the PSP call, so an ambiguous transport failure
        # cannot roll it back and a retry re-uses the same PSP-side idempotency
        # key instead of minting a new one (double-refund).
        request_key = request_token.present? ? request_refund_no : nil
        refund = payment.with_lock do
          replayed = request_key && Payments::Refund.find_by(payment_id: payment.id, out_refund_no: request_key)
          next replayed if replayed

          # Look for an in-flight row to reuse BEFORE checking the ceiling: a
          # stuck "requested"/"processing" row already reserves its own amount,
          # so re-running validate_refundable! against it here would count it
          # against itself and make retrying a full (or ceiling-exhausting)
          # refund permanently unreachable. The ceiling only needs to gate the
          # creation of a genuinely NEW refund row.
          Payments::Refund.where(payment_id: payment.id, amount: amount,
                                 status: Payments::Refund::IN_FLIGHT_STATUSES).first ||
            begin
              self.class.validate_refundable!(payment, amount)
              Payments::Refund.create!(
                payment: payment,
                out_refund_no: request_key || Payments::OutTradeNo.generate(prefix: "rf", customer_id: customer.id),
                amount: amount, reason: reason
              )
            end
        end

        return refund if refund.reload.status.in?(Payments::Refund::TERMINAL_STATUSES)
        AttemptSafety.guard_refund!(refund)
        begin
          res = Payments::Gateway.refund(customer: customer, payment: payment, refund: refund)
        rescue Payments::Errors::ApiError => e
          # Release the reservation only when the gateway explicitly establishes
          # non-execution. An unclassified API error keeps the original operation.
          if AttemptSafety.definitive_rejection?(e)
            refund.mark_failed!(notify: { "error" => "#{e.class}: #{e.message}" })
          end
          raise
        end
        # A TransportError (ambiguous — the PSP may have processed it) intentionally
        # propagates with the row left "requested": the retry path above re-uses it.

        case res[:status]
        when :succeeded
          refund.mark_succeeded!(at: Time.zone.now, psp_refund_id: res[:psp_refund_id],
                                 notify: res[:raw] || {})
        when :processing
          refund.mark_processing!(psp_refund_id: res[:psp_refund_id], notify: res[:raw] || {})
        when :failed
          # Terminal failure from the PSP: record it instead of leaving the
          # refund stranded in `processing` (which the async webhook path,
          # once added, would otherwise be the only way out of).
          refund.mark_failed!(notify: res[:raw] || {})
        end
        refund
      end

      private

      attr_reader :customer, :payment, :reason, :request_token

      def normalized_amount
        Payments::Money.normalize(@amount, self.class.currency_for(payment))
      rescue ArgumentError
        raise Payments::Errors::RefundNotAllowed.new("refund amount must be positive", code: :non_positive)
      end

      # Fits the 32-character out_refund_no budget of every gateway and never
      # collides with generated keys (20 hex characters after the tenant).
      def request_refund_no
        digest = Digest::SHA256.hexdigest("#{payment.id}:#{request_token}")[0, 20]
        "rf-#{customer.id % 100_000_000}-#{digest}"
      end
    end
  end
end
