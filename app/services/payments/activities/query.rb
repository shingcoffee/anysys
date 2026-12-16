# frozen_string_literal: true

module Payments
  module Activities
    class Query
      def self.call(...) = new(...).call

      def initialize(customer:, payment:)
        @customer = customer
        @payment = payment
      end

      def call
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
        result = query_remote
        case result[:status]
        when :succeeded then RecordCapture.from_result(payment: payment, result: result)
        when :failed    then payment.mark_failed!(reason: result[:raw].to_s)
        when :closed    then payment.mark_closed!
        end
        result
      end

      private

      attr_reader :customer, :payment

      def query_remote
        kwargs = { customer: customer, payment: payment }
        if payment.billing_collection?
          kwargs[:merchant_account] = Payments::CredentialResolver.for_payment(customer: customer, payment: payment)
        end
        Payments::Gateway.query(**kwargs)
      end
    end
  end
end
