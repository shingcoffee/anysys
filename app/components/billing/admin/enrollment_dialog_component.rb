# frozen_string_literal: true

module Billing
  module Admin
    # Checkout modal for buying one catalog plan: order summary and optional
    # coupon. Submitting enrolls the customer and continues to checkout
    # (Admin::Settings::Billing::PurchasesController).
    class EnrollmentDialogComponent < ApplicationComponent
      include Presentation

      attr_reader :plan, :catalog

      def initialize(plan:, catalog:, primary: true)
        @plan = plan
        @catalog = catalog
        @primary = primary
      end

      def trigger_class = "btn #{@primary ? 'btn-primary' : 'btn-secondary'} w-full"
      def open? = catalog.enrollment_open?(plan)
      def dialog_id = "subscribe-plan-#{plan.code}"
      def coupon_field_id = "signup-coupon-#{plan.code}"

      def currency = catalog.currency
      def replaces_trial? = catalog.free_trial_subscription?

      def price_cents = plan.price_cents_for(currency)
      def tax_cents = price_cents * catalog.checkout_tax_bps.to_i / 10_000
      def price = billing_amount(price_cents, currency)
      def tax = billing_amount(tax_cents, currency)
      def total = billing_amount(price_cents + tax_cents, currency)

      def interval_name = I18n.t("settings_billing.subscription.intervals.#{plan.interval}")

      def renewal_date
        billing_date(Billing::PlanChangePolicy.period_end(Time.current, interval: plan.interval))
      end
    end
  end
end
