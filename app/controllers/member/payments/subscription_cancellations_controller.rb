# frozen_string_literal: true

module Member
  module Payments
    # Member self-service: cancel a payments-managed subscription.
    #
    # Authorization: member role enforced by RouteAuthorization (URL gate).
    # Isolation matches SubscriptionsController: tenant + (user_id or own
    # payment_method). This is NOT a preview surface — admin users are NOT
    # admitted to writes.
    class SubscriptionCancellationsController < BaseController
      include SubscriptionScope

      def create
        subscription = scoped_subscriptions.find(params[:subscription_id])
        ::Payments::Activities::CancelSubscription.call(
          customer:                current_customer,
          subscription:            subscription,
          detach_orphaned_token:   false
        )
        redirect_to member_payments_subscriptions_path(current_customer_id),
                    notice: t("member.flash.subscriptions.cancelled")
      rescue ::Payments::Errors::Error
        redirect_to member_payments_subscriptions_path(current_customer_id),
                    alert: t("comp_payments.flash.subscription_cancel_unavailable")
      end
    end
  end
end
