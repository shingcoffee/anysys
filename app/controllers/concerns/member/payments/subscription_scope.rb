# frozen_string_literal: true

module Member
  module Payments
    # Tenant + ownership scope for payments-managed member subscriptions.
    # Isolation is user_id on the subscription OR a payment_method owned by
    # current_user, both pinned to the current tenant. Billing mandates are
    # excluded (payments_managed only).
    module SubscriptionScope
      extend ActiveSupport::Concern

      private

      def scoped_subscriptions
        owned_method_ids = ::Payments::PaymentMethod
                             .for_current_customer
                             .for_user(current_user.id)
                             .select(:id)
        base = ::Payments::Subscription.for_current_customer.payments_managed
        base.where(user_id: current_user.id)
            .or(base.where(payment_method_id: owned_method_ids))
      end
    end
  end
end
