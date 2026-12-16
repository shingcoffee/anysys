# frozen_string_literal: true

module Payments
  module Activities
    # Completes a PayPal wallet setup token and stamps the real vault id onto
    # the member's pending PaymentMethod row — the wallet equivalent of the
    # setup_intent.succeeded backfill for cards.
    #
    # Returns :saved | :pending | :failed.
    class CompleteWalletSetup
      def self.call(...) = new(...).call

      def initialize(customer:, user:, payment_method:)
        @customer = customer
        @user = user
        @payment_method = payment_method
      end

      def call
        unless payment_method.customer_id == customer.id && payment_method.user_id == user.id
          raise Payments::Errors::TenantMismatch, "payment method does not belong to the supplied member"
        end
        return :saved if payment_method.chargeable?
        return :failed unless payment_method.pending_setup_id.present?

        placeholder = payment_method.psp_payment_method_id
        result = Payments::Gateway.complete_wallet_setup(
          customer: customer, payment_method: payment_method, request_id: "mpm-#{payment_method.id}"
        )

        case result[:status]
        when :approved then persist_approved!(placeholder, result)
        when :pending then :pending
        else
          payment_method.mark_removed!
          :failed
        end
      end

      private

      attr_reader :customer, :user, :payment_method

      def persist_approved!(placeholder, result)
        payment_method.with_lock do
          payment_method.reload
          return :saved if payment_method.chargeable?
          return :pending unless payment_method.psp_payment_method_id == placeholder

          payment_method.update!(
            psp_payment_method_id: result[:psp_payment_method_id],
            psp_customer_id: result[:psp_customer_id].presence || payment_method.psp_customer_id,
            brand: payment_method.provider,
            last4: nil
          )
        end
        :saved
      end
    end
  end
end
