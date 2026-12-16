# frozen_string_literal: true

module Billing
  module Admin
    # Order summary beside the checkout: plan price, discount, tax, what is due
    # today and when the subscription renews. Until the order is placed it also
    # takes a coupon code (a GET back to the checkout, so nothing is created).
    class CheckoutSummaryComponent < ApplicationComponent
      include Presentation

      def initialize(quote:, customer_id:, plan_code: nil, coupon_code: nil, coupon_errors: [], replaces_trial: false)
        @quote = quote
        @customer_id = customer_id
        @plan_code = plan_code
        @coupon_code = coupon_code
        @coupon_errors = Array(coupon_errors)
        @replaces_trial = replaces_trial
      end

      attr_reader :quote, :plan_code, :coupon_code, :coupon_errors, :replaces_trial

      def money(cents) = billing_amount(cents, quote.currency)

      def interval_name = I18n.t("settings_billing.subscription.intervals.#{quote.interval}")

      def recurring_price
        period = quote.interval == "yearly" ? "yearly" : "monthly"
        I18n.t("settings_billing.checkout.recurring_price.#{period}", amount: money(quote.renewal_cents))
      end

      def renewal_note
        if quote.trial?
          I18n.t("settings_billing.checkout.trial_then", amount: recurring_price, date: billing_date(quote.renews_at))
        else
          I18n.t("settings_billing.checkout.renews", amount: recurring_price, date: billing_date(quote.renews_at))
        end
      end

      def coupon_entry? = plan_code.present?
      def coupon_applied? = coupon_code.present? && coupon_errors.empty? && quote.discount_cents.positive?

      def coupon_url = helpers.new_admin_settings_billing_checkout_path(@customer_id)
      def remove_coupon_url = helpers.new_admin_settings_billing_checkout_path(@customer_id, plan: plan_code)
    end
  end
end
