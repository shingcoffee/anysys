# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      class SubscriptionsController < BaseController
        def show
          assign_subscription_overview
        end

        def update
          attributes = subscription_params.to_h.symbolize_keys
          @request_key = attributes[:request_key]
          @form = subscription_form(attributes)
          plan = ::Billing::Plan.find_by(code: attributes[:plan_code])
          coupon = ::Billing::Coupon.find_by(code: attributes[:coupon_code]) if attributes[:coupon_code].present?

          @form.errors.add(:plan_code, t("admin_settings.errors.validations.plan_not_active")) unless plan
          unless valid_billing_request_key?(@request_key)
            @form.errors.add(:request_key, t("admin_settings.errors.validations.billing_request_key"))
          end
          if !live_subscription && attributes[:coupon_code].present? && !coupon
            @form.errors.add(:coupon_code, t("admin_settings.errors.validations.coupon_not_found"))
          end
          if @form.errors.any?
            return render_subscription_failure(::Billing::Result.new(status: :invalid, form: @form,
                                                                      errors: @form.errors.messages))
          end

          result = if live_subscription
                     ::Billing::Activities::ChangePlan.call(subscription: live_subscription, new_plan: plan,
                                                           request_key: @request_key)
                   else
                     ::Billing::Activities::Subscribe.call(customer: current_customer, plan: plan, coupon: coupon,
                                                          request_key: @request_key)
                   end
          assign_billing_result(result)
          case result.status
          when :active, :trialing
            redirect_subscription("subscribed", name: plan.name)
          when :applied
            redirect_subscription("plan_changed", name: plan.name)
          when :scheduled
            redirect_subscription("plan_change_scheduled", date: l(result.plan_change.effective_at, format: :long))
          when :awaiting_payment
            result.plan_change ? collect_plan_change_payment(result) : redirect_subscription("subscription_pending")
          when :unchanged
            redirect_subscription("unchanged")
          else
            render_subscription_failure(result)
          end
        end

        private

        def subscription_params
          params.require(:billing_subscription).permit(:plan_code, :coupon_code, :request_key)
        end

        # An upgrade charged now continues to checkout for its proration invoice.
        def collect_plan_change_payment(result)
          invoice = result.plan_change.proration_invoice
          return redirect_subscription("plan_change_pending") unless invoice

          prepared = ::Billing::Activities::PrepareSubscriptionOneTimeInvoice.call(
            customer: current_customer, subscription: result.subscription, invoice_id: invoice.id
          )
          case prepared.status
          when :succeeded
            redirect_to admin_settings_billing_invoice_path(current_customer_id, prepared.invoice),
                        status: :see_other, notice: t("admin_settings.flash.billing.collection.succeeded")
          when :ready
            redirect_to_checkout(prepared.invoice)
          else
            redirect_subscription("plan_change_pending")
          end
        end
      end
    end
  end
end
