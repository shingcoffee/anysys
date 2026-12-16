# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      # Starts a one-time payment from the subscription settings surface.
      #
      # POST /:cid/admin/settings/billing/subscription/one_time_payment
      # Authorization is enforced globally by RouteAuthorization. A supplied
      # invoice_id is looked up with for_current_customer before preparation
      # so a foreign id 404s even for a platform owner on another tenant URL.
      class SubscriptionOneTimePaymentsController < BaseController
        before_action :set_private_headers

        def create
          permitted = one_time_payment_params(:invoice_id)
          ::Billing::Invoice.for_current_customer.find(permitted[:invoice_id]) if permitted[:invoice_id].present?

          prepared = ::Billing::Activities::PrepareSubscriptionOneTimeInvoice.call(
            customer: current_customer, subscription: live_subscription, invoice_id: permitted[:invoice_id]
          )
          return redirect_to_paid_invoice(prepared.invoice) if prepared.status == :succeeded
          return render_subscription_failure(prepared, one_time: true) unless prepared.status == :ready

          result = ::Billing::Activities::StartOneTimePayment.call(
            invoice: prepared.invoice, provider: permitted[:provider], openid: permitted[:openid], request: request,
            actor: current_user, authorize_renewal: permitted[:authorize_renewal] == "1"
          )
          payment_page = invoice_payment_path(prepared.invoice)
          case result.status
          when :succeeded then redirect_to_paid_invoice(prepared.invoice)
          when :action_required then redirect_to payment_page, status: :see_other
          when :pending
            redirect_to payment_page, status: :see_other, notice: t("admin_settings.flash.billing.collection.pending")
          else render_subscription_failure(result, one_time: true)
          end
        end
      end
    end
  end
end
