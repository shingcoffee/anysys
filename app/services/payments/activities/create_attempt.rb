# frozen_string_literal: true

module Payments
  module Activities
    # Inserts a payment attempt under a fresh out_trade_no once the plan's
    # payment quota allows it. Call inside the caller's order lock so that
    # overlapping requests cannot each insert an attempt.
    class CreateAttempt
      def self.call(...) = new(...).call

      def initialize(customer:, prefix:, **attributes)
        @customer = customer
        @prefix = prefix
        @attributes = attributes
      end

      def call
        Billing::Quota::Guard.check!(customer: customer, item_key: "payment", error: Payments::Errors::PlanLimitReached)
        Payments::Payment.create!(
          out_trade_no: Payments::OutTradeNo.generate(prefix: prefix, customer_id: customer.id), **attributes
        )
      end

      private

      attr_reader :customer, :prefix, :attributes
    end
  end
end
