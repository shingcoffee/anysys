# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      # Buys a paid plan in one step: enrolls the customer (ending the onboarding
      # free trial if it is still running) and continues to checkout for the
      # initial invoice.
      #
      # POST /:cid/admin/settings/billing/subscription/purchase
      # Authorization is enforced globally by RouteAuthorization; every lookup
      # is scoped to current_customer. Paid subscribers change plans through
      # SubscriptionsController#update instead.
      class PurchasesController < BaseController
        before_action :set_private_headers

        def create
          attributes = purchase_params.to_h.symbolize_keys
          @request_key = attributes[:request_key]
          @form = subscription_form(attributes)
          plan = ::Billing::Plan.active.find_by(code: attributes[:plan_code])
          coupon = ::Billing::Coupon.find_by(code: attributes[:coupon_code]) if attributes[:coupon_code].present?

          @form.errors.add(:plan_code, t("admin_settings.errors.validations.plan_not_active")) unless plan
          unless valid_billing_request_key?(@request_key)
            @form.errors.add(:request_key, t("admin_settings.errors.validations.billing_request_key"))
          end
          if attributes[:coupon_code].present? && !coupon
            @form.errors.add(:coupon_code, t("admin_settings.errors.validations.coupon_not_found"))
          end
          if @form.errors.any?
            return render_subscription_failure(::Billing::Result.new(status: :invalid, form: @form,
                                                                      errors: @form.errors.messages))
          end

          result = ::Billing::Activities::Purchase.call(customer: current_customer, plan: plan, coupon: coupon,
                                                         request_key: @request_key)
          case result.status
          when :active, :trialing
            redirect_subscription("subscribed", name: plan.name)
          when :awaiting_payment
            collect_initial_payment(result)
          when :unchanged
            return collect_initial_payment(result) if awaiting_initial_payment?(result)

            redirect_subscription("unchanged")
          else
            render_subscription_failure(result)
          end
        end

        private

        def purchase_params
          params.require(:billing_subscription).permit(:plan_code, :coupon_code, :request_key)
        end

        def awaiting_initial_payment?(result)
          result.reason == :request_replayed && result.subscription&.status == "pending"
        end

        def collect_initial_payment(result)
          prepared = ::Billing::Activities::PrepareSubscriptionOneTimeInvoice.call(
            customer: current_customer, subscription: result.subscription, invoice_id: result.invoice&.id
          )
          if prepared.status == :succeeded
            return redirect_to admin_settings_billing_invoice_path(current_customer_id, prepared.invoice),
                               status: :see_other, notice: t("admin_settings.flash.billing.collection.succeeded")
          end
          return redirect_subscription("subscription_pending") unless prepared.status == :ready && prepared.invoice

          redirect_to_checkout(prepared.invoice)
        end
      end
    end
  end
end
