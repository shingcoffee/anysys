# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      # One-time checkout for a single invoice. A purchase's unpaid initial
      # invoice is paid through the subscription checkout instead.
      #
      # Placed under /:cid/admin/settings/billing/invoices/:invoice_id/one_time_payment
      # (admin URL area). Authorization is enforced globally by RouteAuthorization.
      #
      # TENANT SCOPING: set_invoice uses for_current_customer so a cross-tenant
      # ID yields 404 rather than leaking another tenant's invoice — including
      # when a platform owner is on another tenant's URL.
      class OneTimePaymentsController < BaseController
        include ::Billing::OneTimePaymentFlow

        before_action :set_invoice
        before_action :set_private_headers

        # GET — read-only. Query-string hints never start or confirm a payment.
        def show
          return redirect_to_paid_invoice(@invoice) if @invoice.paid?
          return redirect_to payment_page_path, status: :see_other if @invoice.purchase_checkout?

          @collection = billing_invoice_collection(@invoice)
          @saved_method_charging = saved_method_charging?
          unless @collection[:can_pay_one_time] || @saved_method_charging
            return redirect_to admin_settings_billing_invoice_path(current_customer_id, @invoice), status: :see_other,
                               alert: billing_failure_message(::Billing::Result.new(status: :blocked, reason: @collection[:reason]))
          end

          assign_checkout
          render :show
        end

        def create
          permitted = one_time_payment_params
          start_one_time_payment(provider: permitted[:provider], openid: permitted[:openid],
                                 authorize_renewal: permitted[:authorize_renewal] == "1")
        end

        private

        def set_invoice
          @invoice = ::Billing::Invoice.for_current_customer.find(params[:invoice_id])
        end

        def payment_page_path = invoice_payment_path(@invoice)
        def paid_page_path = admin_settings_billing_invoice_path(current_customer_id, @invoice)

        def assign_checkout
          @providers = billing_one_time_provider_options(@invoice.currency)
          @payment_action = ::Billing::OneTimePaymentAction.for(invoice: @invoice)
          @saved_method = chargeable_payment_method(@invoice) unless @saved_method_charging || @payment_action
          @pending_provider = pending_one_time_provider unless @payment_action
          @renewal_providers = renewal_provider_keys(@invoice)
        end

        def render_payment_failure(result)
          @invoice.reload
          @collection = billing_invoice_collection(@invoice)
          @saved_method_charging = saved_method_charging?
          assign_checkout
          @one_time_error = billing_failure_message(result)
          respond_billing_failure(result, template: :show, error: @one_time_error)
        end
      end
    end
  end
end
