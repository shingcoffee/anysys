# frozen_string_literal: true

module Billing
  module Admin
    # Customer settings presentation of one invoice (Area b) — the on-screen
    # view and the print-friendly page share this document.
    class CustomerInvoiceDetailComponent < InvoiceDetailComponent
      def initialize(**options)
        super(**options, platform: false, customer_settings: true)
      end

      def show_collection_row?
        !printable && !(invoice.status.to_s == "paid" && fact(invoice, :settlement_review_code).blank?)
      end
    end
  end
end
