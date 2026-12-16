# frozen_string_literal: true

module Member
  module Payments
    # Member self-service: start WeChat Pay agreement signup for a
    # pending_sign payments-managed subscription.
    #
    # Authorization: member role enforced by RouteAuthorization (URL gate).
    # This is NOT a preview surface — admin users are NOT admitted.
    class SubscriptionSignaturesController < BaseController
      include ComponentPageRendering
      include SubscriptionScope

      def create
        subscription = scoped_subscriptions.find(params[:subscription_id])
        result = ::Payments::Activities::StartAgreementSignup.call(
          customer: current_customer,
          user: current_user,
          subscription: subscription,
          request: request,
          openid: normalized_openid
        )
        if result.status == :started
          render ::Payments::CheckoutsController::FLOW_COMPONENTS.fetch(result.flow).new(payment: result.payment)
        else
          redirect_to member_payments_subscriptions_path(current_customer_id),
                      alert: t("comp_payments.flash.agreement_signup_invalid")
        end
      rescue ::Payments::Errors::TenantMismatch
        raise ActiveRecord::RecordNotFound
      rescue ::Payments::Errors::Error
        redirect_to member_payments_subscriptions_path(current_customer_id),
                    alert: t("comp_payments.flash.agreement_signup_unavailable")
      end

      private

      def normalized_openid
        value = params[:openid].to_s.presence
        value if value&.match?(::Payments::Activities::StartAgreementSignup::OPENID_FORMAT)
      end

      # WeChat in-app browsers parse as older Chrome/Safari, which
      # ApplicationController's allow_browser :modern would 406. Same seam as
      # Payments::CheckoutsController.
      def allow_browser(versions:, block:)
      end
    end
  end
end
