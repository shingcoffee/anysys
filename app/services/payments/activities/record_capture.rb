# frozen_string_literal: true

module Payments
  module Activities
    # Records a PSP-confirmed capture. Every path that learns of one (webhook,
    # status query, off-session token charge) goes through here, so the money
    # guards and the follow-up projections cannot drift apart.
    #
    # A capture whose amount or currency disagrees with the recorded payment is
    # refused and logged, not raised: a retry would not change the PSP's answer,
    # and the payment stays non-terminal for review. A nil amount or currency
    # means "not asserted", unless the caller sets `amount_required`.
    class RecordCapture
      def self.call(...) = new(...).call

      # Records a gateway's :succeeded result; whatever it leaves out is read
      # from the gateway's parse of the raw PSP payload. With
      # +enforce_reported_amount+ the gateway may demand that an amount be present.
      def self.from_result(payment:, result:, notify: result[:raw], enforce_reported_amount: true)
        capture = Payments::Gateways.for(payment.provider).reported_capture(result[:raw])
        call(
          payment: payment, amount: result[:amount] || capture[:amount],
          currency: result[:currency] || capture[:currency], psp_transaction_id: result[:psp_transaction_id],
          at: result[:settled_at] || result[:paid_at] || capture[:settled_at] || Time.zone.now,
          notify: notify, amount_required: enforce_reported_amount && capture[:amount_required]
        )
      end

      # Billing invoice orders settle their invoice too. The payment and the
      # invoice commit separately, so a replayed success retries only this.
      def self.settle_invoice!(payment)
        invoice_id = payment.payment_order&.billing_invoice_id
        return unless invoice_id && payment.customer_id == Billing::Collector::PLATFORM_OWNER_CUSTOMER_ID

        invoice = Billing::Invoice.unscoped_by_tenant.find(invoice_id)
        result = Billing::Activities::MarkInvoicePaid.call(invoice: invoice, payment: payment, source: :gateway)
        unless result.status.in?(%i[paid unchanged review_required])
          raise Payments::Errors::TransportError, "billing settlement projection incomplete: #{result.reason}"
        end
        result
      end

      def initialize(payment:, amount:, currency:, psp_transaction_id:, at:, notify:, amount_required: false)
        @payment = payment
        @amount = amount
        @currency = currency
        @psp_transaction_id = psp_transaction_id
        @at = at
        @notify = notify
        @amount_required = amount_required
      end

      # True when the capture was recorded.
      def call
        unless matches_payment?
          Rails.logger.error(
            "[payments.capture] amount mismatch out_trade_no=#{payment.out_trade_no} " \
            "expected=#{payment.amount} notified=#{amount} #{currency}; not marking paid"
          )
          return false
        end

        payment.mark_succeeded!(psp_id: psp_transaction_id, at: at, notify: notify)
        self.class.settle_invoice!(payment)
        reactivate_paused_subscription
        true
      end

      private

      attr_reader :payment, :amount, :currency, :psp_transaction_id, :at, :notify

      def matches_payment?
        return false if amount.nil? && @amount_required
        return false if currency.present? && currency.to_s.upcase != payment.payment_order.currency.to_s.upcase

        amount.nil? || amount.to_d == payment.amount
      end

      # A recurring period whose charge stalled on issuer authentication pauses
      # its subscription; capturing that period reactivates it, re-anchored from
      # now so the cron does not immediately re-bill every period of the pause.
      def reactivate_paused_subscription
        subscription_id = payment.payment_order.subscription_id
        return unless subscription_id

        subscription = Payments::Subscription.unscoped_by_tenant.payments_managed
                                             .find_by(id: subscription_id, customer_id: payment.customer_id,
                                                      provider: payment.provider)
        subscription&.reactivate_paused!
      end
    end
  end
end
