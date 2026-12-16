# frozen_string_literal: true

module Payments
  module Admin
    # Renders a refund form for a single payment, allowing an admin to pick
    # amount (capped at the original amount) and reason. Used by the admin
    # transaction show page.
    class RefundDialogComponent < ApplicationComponent
      include CurrencyFormatting
      include Payments::Labels

      def initialize(payment:)
        @payment = payment
        @request_token = SecureRandom.uuid
      end

      attr_reader :payment, :request_token

      def formatted_amount
        format_money(payment.amount, payment.payment_order.currency)
      end

      def status_label = label_for_payment_status(payment.status)
      def provider_label = label_for_provider(payment.provider)
    end
  end
end
