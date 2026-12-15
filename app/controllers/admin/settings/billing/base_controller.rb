# frozen_string_literal: true

require "ostruct"

module Admin
  module Settings
    module Billing
      # Shared base for consolidated billing customer-settings controllers.
      #
      # Placed under /:cid/admin/settings/billing/* (first-class settings area).
      # Authorization is enforced globally by RouteAuthorization — the /admin/
      # path prefix guarantees that only admin or owner users reach these
      # controllers. Individual controllers must not add a redundant
      # before_action :authenticate_user! or role check.
      #
      # All subclasses must scope every record lookup to the current customer via
      # for_current_customer (TenantScoped) or an explicit customer_id condition
      # to prevent cross-tenant leakage.
      class BaseController < ApplicationController
        include ::Billing::Pagination
        include ::Billing::ControllerPresentation

        CHECKOUT_SESSION_KEY = :billing_checkout

        dashboard_menu_item :settings

        private

        # Stored live status is a uniqueness/worker predicate, not authority for
        # a logically ended enrollment. This read never performs expiration.
        def live_subscription
          return @live_subscription if instance_variable_defined?(:@live_subscription)
          @live_subscription = ::Billing::Entitlements.current_subscription(customer: current_customer)
        end

        def billing_currency
          live_subscription ? live_subscription.currency : ::Billing::CurrencyResolver.for_customer(current_customer)
        end

        def assign_subscription_overview
          @subscription = live_subscription
          @latest_subscription = ::Billing::Subscription.for_current_customer
                                  .order(created_at: :desc, id: :desc).first
          @pending_plan_change = pending_plan_change
          @plans = ::Billing::Plan.active.includes(:plan_limits).ordered
          @enabled_items = ::Billing::CountableItem.enabled.ordered
          @currency = billing_currency
          @entitlements = ::Billing::Entitlements.for(customer: current_customer)
          @usage = billing_usage(current_customer)
          @coupon_benefit = billing_coupon_benefit(@subscription, pending_change: @pending_plan_change)
          @subscription_actions = billing_subscription_actions(@subscription, pending_change: @pending_plan_change)
          @can_cancel = @subscription_actions.fetch(:can_cancel)
          @can_resume = @subscription_actions.fetch(:can_resume)
          recovery_invoices = ::Billing::Invoice.for_current_customer.where(status: %w[open uncollectible])
                              .order(created_at: :desc, id: :desc).to_a
          @recovery = billing_subscription_recovery(@subscription, invoices: recovery_invoices,
                                                    entitlements: @entitlements, actions: @subscription_actions)
          @one_time_payment = billing_subscription_one_time_payment(@subscription, invoices: recovery_invoices)
          @one_time_open ||= false
          @checkout_tax_bps = ::Billing::PlanChangePolicy.settings.tax_rate_bps
          assign_billing_methods
          unless instance_variable_defined?(:@request_key)
            @request_key = params.permit(:request_key)[:request_key] || @pending_plan_change&.request_key || SecureRandom.uuid
          end
          @form ||= subscription_form(plan_code: nil, coupon_code: nil, request_key: @request_key)
          @contract = @form
        end

        def assign_billing_methods
          @subscription = live_subscription
          @currency = billing_currency
          @payment_methods = ::Billing::PaymentMethod.for_current_customer
                             .order(created_at: :desc, id: :desc)
          @payment_method = @payment_methods.default_method.first
          assign_provider_options
        end

        def assign_provider_options
          @provider_options = ::Billing::PresentationFacts.provider_options(customer: current_customer, currency: @currency)
          @available_providers = @provider_options.select { |option| option.fetch(:enabled) }.map { |option| option.fetch(:key) }
        end

        def pending_plan_change
          return unless live_subscription
          ::Billing::PlanChange.for_current_customer
            .where(billing_subscription_id: live_subscription.id, status: %w[awaiting_payment scheduled])
            .order(created_at: :desc, id: :desc).first
        end

        def subscription_form(attributes)
          klass = live_subscription ? ::Billing::Contracts::ChangePlan : ::Billing::Contracts::Subscribe
          klass.new(OpenStruct.new(attributes.merge(currency: billing_currency)))
        end

        def assign_billing_result(result)
          remove_instance_variable(:@live_subscription) if instance_variable_defined?(:@live_subscription)
          @result = result
          @form = result.form if result.form
          @contract = @form
          @errors = result.errors
        end

        def billing_failure_status(result)
          %i[conflict blocked exhausted skipped].include?(result.status) ? :conflict : :unprocessable_entity
        end

        def billing_failure_message(result)
          t(billing_reason_key(result.reason) || "admin_settings.flash.billing.command_invalid")
        end

        def render_subscription_failure(result)
          assign_billing_result(result)
          respond_to do |format|
            format.html do
              assign_subscription_overview
              flash.now[:alert] = billing_failure_message(result)
              render "admin/settings/billing/subscriptions/show", status: billing_failure_status(result)
            end
            format.json do
              render json: { status: result.status, reason: result.reason, error: billing_failure_message(result) },
                     status: billing_failure_status(result)
            end
          end
        end

        def redirect_subscription(key, **values)
          redirect_to admin_settings_billing_subscription_path(current_customer_id), status: :see_other,
                      notice: t("admin_settings.flash.subscriptions.#{key}", **values)
        end

        def set_private_headers
          response.headers["Cache-Control"] = "no-store, private"
          response.headers["Referrer-Policy"] = "no-referrer"
        end

        # Starts a one-time payment for a prepared invoice and redirects to its
        # outcome. Returns the failed Result, without responding, for the caller.
        def redirect_to_one_time_payment(invoice:, provider:, openid: nil)
          result = ::Billing::Activities::StartOneTimePayment.call(invoice: invoice, provider: provider,
                                                                   openid: openid, request: request)
          case result.status
          when :succeeded
            redirect_to admin_settings_billing_invoice_path(current_customer_id, invoice), status: :see_other,
                        notice: t("admin_settings.flash.billing.collection.succeeded")
          when :action_required
            redirect_to admin_settings_billing_invoice_one_time_payment_path(current_customer_id, invoice), status: :see_other
          when :pending
            redirect_to admin_settings_billing_invoice_one_time_payment_path(current_customer_id, invoice), status: :see_other,
                        notice: t("admin_settings.flash.billing.collection.pending")
          else
            return result
          end
          nil
        end

        # The default saved method, when it can collect this invoice now.
        # Manual-collection invoices are never charged to a saved method.
        def chargeable_payment_method(invoice)
          return if invoice.effective_collection_mode == "manual"

          method = ::Billing::PaymentMethod.for_current_customer.default_method.first
          method if method && ::Billing::Providers.readiness_reason(payment_method: method, invoice: invoice).nil?
        end

        # A purchase continues to the invoice's one-time payment page. Without a
        # chargeable saved method it detours through payment method setup, and
        # resume_checkout brings the admin back once a method is ready.
        def redirect_to_checkout(invoice)
          if invoice.effective_collection_mode != "manual" && !chargeable_payment_method(invoice)
            session[CHECKOUT_SESSION_KEY] = { "customer_id" => current_customer_id.to_s, "invoice_id" => invoice.id }
            return redirect_to admin_settings_billing_payment_methods_path(current_customer_id), status: :see_other,
                               notice: t("admin_settings.flash.billing.checkout.add_payment_method")
          end

          redirect_to admin_settings_billing_invoice_one_time_payment_path(current_customer_id, invoice), status: :see_other
        end

        # Returns true after redirecting to the remembered checkout. The memo is
        # dropped once its invoice is settled or gone, and kept while no method
        # can collect it yet.
        def resume_checkout
          memo = session[CHECKOUT_SESSION_KEY]
          return false unless memo.is_a?(Hash) && memo["customer_id"] == current_customer_id.to_s

          invoice = ::Billing::Invoice.for_current_customer.find_by(id: memo["invoice_id"])
          unless invoice&.status.in?(%w[open uncollectible])
            session.delete(CHECKOUT_SESSION_KEY)
            return false
          end
          return false unless chargeable_payment_method(invoice)

          session.delete(CHECKOUT_SESSION_KEY)
          redirect_to admin_settings_billing_invoice_one_time_payment_path(current_customer_id, invoice), status: :see_other,
                      notice: t("admin_settings.flash.billing.checkout.method_ready")
          true
        end

        def valid_billing_request_key?(value)
          value.is_a?(String) && value.match?(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i)
        end
      end
    end
  end
end
