# frozen_string_literal: true

module Platform
  module Customers
    # The tenant's platform billing subscription at a glance, linking to the
    # full record in Platform / Billing.
    class SubscriptionComponent < ApplicationComponent
      include Billing::Admin::Presentation

      def initialize(subscription:, platform_customer_id:)
        @subscription = subscription
        @platform_customer_id = platform_customer_id
      end

      attr_reader :subscription

      def status_label = t("comp_billing.subscription_summary.statuses.#{subscription.status}")

      def status_variant
        Billing::Admin::SubscriptionsTableComponent::STATUS_BADGE_MAP.fetch(subscription.status.to_s, :default)
      end

      def plan_name = snapshot_name(subscription)

      def price
        t("maint_platform.customers.show.subscription.price_value",
          amount: billing_amount(subscription.amount_cents, subscription.currency),
          interval: t("comp_billing.plan_form.intervals.#{subscription.interval}"))
      end

      def trialing? = subscription.status == "trialing" && subscription.trial_end.present?

      def subscription_path
        helpers.admin_maintenance_platform_billing_subscription_path(@platform_customer_id, subscription)
      end
    end
  end
end
