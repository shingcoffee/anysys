# frozen_string_literal: true

module Payments
  module Gateways
    class Base
      # Recurring for token gateways (Stripe, PayPal): our engine owns the
      # subscription lifecycle (Subscription + cron), and each period is an
      # off-session #charge_token against the subscription's vaulted token.
      module TokenRecurring
        ChargeAmount = Struct.new(:amount, :currency, :subject, keyword_init: true)

        # Local-state only: a vaulted token must exist before charges start.
        def subscribe(subscription:)
          { status: :pending_sign }
        end

        # Local-state flip; detaching the token is a separate operation.
        def cancel_subscription(subscription:)
          { status: :cancelled }
        end

        def charge_subscription(subscription:, payment:)
          order = ChargeAmount.new(amount: payment.amount, currency: payment_currency(payment, subscription),
                                   subject: subscription.plan_name)
          charge_token(order: order, payment: payment, payment_method: subscription.payment_method)
        end

        private

        def payment_currency(payment, subscription)
          order = payment.respond_to?(:payment_order) ? payment.payment_order : nil
          order&.currency.presence || subscription.currency
        end
      end
    end
  end
end
