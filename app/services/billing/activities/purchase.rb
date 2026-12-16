# frozen_string_literal: true

module Billing
  module Activities
    # Buys a paid plan for a customer without a paid subscription: no live
    # subscription at all, or only the onboarding free trial. The free trial is
    # ended in the same transaction so the new enrollment can take its place;
    # until the initial invoice settles, the customer keeps the free plan's
    # fallback access (which runs from signup, not from the trial row).
    class Purchase
      def self.call(...) = new(...).call

      def initialize(customer:, plan:, request_key:, coupon: nil, collect: true)
        @customer = customer
        @plan = plan
        @request_key = request_key
        @coupon = coupon
        @collect = collect
      end

      def call
        return subscribe if replay?

        rejected = nil
        result = Result.transaction(customer) do
          live = Entitlements.current_subscription(customer: customer)
          if live && !free_trial?(live)
            next Result.new(status: :unchanged, subscription: live, reason: :live_subscription_exists)
          end

          end_free_trial(live) if live
          subscribed = subscribe
          next subscribed if %i[active awaiting_payment trialing].include?(subscribed.status)

          rejected = subscribed
          raise ActiveRecord::Rollback
        end
        result || rejected
      end

      private

      attr_reader :customer, :plan, :request_key, :coupon, :collect

      def subscribe
        Subscribe.call(customer: customer, plan: plan, coupon: coupon, request_key: request_key, collect: collect)
      end

      def replay?
        Subscription.unscoped_by_tenant.exists?(customer_id: customer.id, request_key: request_key)
      end

      def free_trial?(subscription)
        subscription.status == "trialing" && subscription.amount_cents.to_i.zero?
      end

      def end_free_trial(subscription)
        change = subscription.pending_plan_change
        change&.update!(status: "cancelled", cancelled_at: Time.current) if change&.status == "scheduled"
        now = Time.current
        subscription.update!(status: "cancelled", ended_at: now, cancelled_at: now, cancel_at_period_end: false)
      end
    end
  end
end
