# frozen_string_literal: true

module Admin
  module Modules
    module Payments
      # Admin cancel of a payments-managed member subscription.
      # Authorization + tenant context are enforced by RouteAuthorization
      # (admin/owner only under /:cid/admin/…). Billing mandates are excluded
      # by the payments_managed scope.
      class SubscriptionCancellationsController < BaseController
        def create
          subscription = scoped_subscriptions.find(params[:subscription_id])
          ::Payments::Activities::CancelSubscription.call(
            customer: current_customer,
            subscription: subscription
          )
          redirect_to admin_modules_payments_subscription_path(current_customer_id, subscription),
                      notice: t("comp_payments.flash.subscription_cancelled")
        rescue ::Payments::Errors::Error
          redirect_to admin_modules_payments_subscription_path(current_customer_id, subscription),
                      alert: t("comp_payments.flash.subscription_cancel_unavailable")
        end
      end
    end
  end
end
