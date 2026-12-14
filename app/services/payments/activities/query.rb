# frozen_string_literal: true

module Payments
  module Activities
    class Query
      def self.call(customer:, payment:)
        unless payment.customer_id == customer.id
          raise Payments::Errors::TenantMismatch, "payment query customer does not match the captured record"
        end
        # Recover a missing projection without depending on another PSP read
        # once the capture itself has already committed.
        if payment.reload.status == "succeeded"
          RecordCapture.settle_invoice!(payment)
          return { status: :succeeded, psp_transaction_id: payment.psp_transaction_id,
                   amount: payment.amount, currency: payment.payment_order.currency,
                   settled_at: payment.paid_at, raw: payment.raw_notify }
        end
        result = query_remote(customer, payment)
        case result[:status]
        when :succeeded
          payload = result[:raw].is_a?(Hash) ? result[:raw] : {}
          capture = Payments::Gateways.for(payment.provider).reported_capture(payload)
          RecordCapture.call(
            payment: payment, amount: result[:amount] || capture[:amount],
            currency: result[:currency] || capture[:currency], psp_transaction_id: result[:psp_transaction_id],
            at: result[:settled_at] || result[:paid_at] || capture[:settled_at] || Time.zone.now,
            notify: result[:raw], amount_required: capture[:amount_required]
          )
        when :failed
          payment.mark_failed!(reason: result[:raw].to_s)
        when :closed
          payment.mark_closed!
        end
        result
      end

      def self.query_remote(customer, payment)
        kwargs = { customer: customer, payment: payment }
        if payment.billing_collection?
          kwargs[:merchant_account] = Payments::CredentialResolver.for_payment(customer: customer, payment: payment)
        end
        Payments::Gateway.query(**kwargs)
      end
      private_class_method :query_remote
    end
  end
end
