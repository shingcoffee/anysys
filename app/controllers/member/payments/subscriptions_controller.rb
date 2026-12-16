# frozen_string_literal: true

module Member
  module Payments
    # Member self-service: view own recurring subscriptions.
    #
    # Authorization: member role enforced by RouteAuthorization (URL gate).
    # Isolation is user_id on the subscription OR a payment_method owned by
    # current_user, both pinned to the current tenant. Billing mandates are
    # excluded (payments_managed only). pending_sign rows for pay-and-sign
    # gateways are surfaced so the member can complete agreement signup.
    #
    # This is NOT a preview surface — admin users are NOT admitted.
    class SubscriptionsController < BaseController
      include SubscriptionScope
      include ::Payments::SubscriptionPeriodPayments

      before_action :set_subscription, only: :show

      def index
        @subscriptions = scoped_subscriptions.includes(:payment_method).order(created_at: :desc).limit(100)
        render subscriptions_component(@subscriptions)
      end

      def show
        render subscriptions_component([ @subscription ])
      end

      private

      def subscriptions_component(subscriptions)
        ::Payments::Member::SubscriptionsComponent.new(
          subscriptions:   subscriptions,
          cancel_url_for:  ->(sub) { member_payments_subscription_cancellation_path(current_customer_id, sub) },
          recovery_for:    ->(sub) { recovery_context(sub) },
          publishable_key: stripe_publishable_key,
          sign_url_for:    ->(sub) { sign_url_for(sub) }
        )
      end

      # On-session SCA recovery: a paused subscription whose latest charge stalled
      # on issuer authentication has a pending payment carrying the PaymentIntent
      # client_secret. Surface it so the member can complete 3DS in the browser.
      def recovery_context(sub)
        return nil unless sub.status == "paused"

        payment = recovery_payment_for(sub)
        return nil unless payment

        { client_secret: payment.recovery_client_secret }
      end

      def recovery_payment_for(sub)
        subscription_period_payments(sub)
          .where(status: "pending")
          .order(created_at: :desc)
          .detect(&:requires_action?)
      end

      def sign_url_for(subscription)
        return unless subscription.status.to_s == "pending_sign"
        return unless ::Payments::Gateways.find(subscription.provider)&.member_recurring_flow == :pay_and_sign

        member_payments_subscription_signature_path(current_customer_id, subscription)
      end

      def set_subscription
        @subscription = scoped_subscriptions.find(params[:id])
      end
    end
  end
end
