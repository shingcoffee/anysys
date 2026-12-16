# frozen_string_literal: true

module Payments
  # Period charges minted by ChargeDueSubscriptions as `sub-<id>-<YYYY-MM-DD>`.
  # A bare `sub-<id>-%` LIKE also matches `sub-<id><more digits>-…` (sub 1 vs
  # sub 10). Pin the suffix to a calendar date so the prefix cannot widen.
  module SubscriptionPeriodPayments
    extend ActiveSupport::Concern

    PERIOD_DATE_LENGTH = "YYYY-MM-DD".length

    private

    def subscription_period_payments(subscription)
      prefix = "sub-#{subscription.id}-"
      ::Payments::Payment
        .for_current_customer
        .joins(:payment_order)
        .where("payment_orders.external_ref LIKE ?",
               "#{::Payments::Payment.sanitize_sql_like(prefix)}%")
        .where("LENGTH(payment_orders.external_ref) = ?", prefix.length + PERIOD_DATE_LENGTH)
    end
  end
end
