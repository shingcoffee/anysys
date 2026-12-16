# frozen_string_literal: true

module Billing
  module Activities
    # Abandons an unpaid purchase so another plan can be bought: voids the
    # initial invoice and ends the pending enrollment. Refused (by VoidInvoice)
    # while any collection for the invoice may still capture money.
    class AbandonCheckout
      def self.call(invoice:, at: Time.current)
        Collector.with_invoice(invoice) do
          subscription = invoice.subscription.reload
          unless invoice.purpose == "initial" && subscription.status == "pending"
            next Result.new(status: :unchanged, invoice: invoice, subscription: subscription)
          end

          voided = VoidInvoice.call(invoice: invoice)
          next voided unless voided.status == :voided

          subscription.update!(status: "cancelled", ended_at: at, cancelled_at: at, cancel_at_period_end: false)
          Result.new(status: :cancelled, invoice: invoice, subscription: subscription)
        end
      end
    end
  end
end
