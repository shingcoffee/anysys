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

        # Remembers the payment method a checkout is authorizing at its provider,
        # so the provider's return lands back on that checkout.
        CHECKOUT_SESSION_KEY = :billing_checkout
        CONFLICT_STATUSES = %i[conflict blocked exhausted skipped].freeze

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
          @checkout_invoice = open_checkout_invoice
          @one_time_payment = billing_subscription_one_time_payment(@subscription, invoices: recovery_invoices) unless @checkout_invoice
          @one_time_open ||= false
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
          @provider_options = ::Billing::PresentationFacts.provider_options(customer: current_customer, currency: @currency)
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

        def subscription_params
          params.require(:billing_subscription).permit(:plan_code, :coupon_code, :request_key)
        end

        def assign_billing_result(result)
          remove_instance_variable(:@live_subscription) if instance_variable_defined?(:@live_subscription)
          @result = result
          @form = result.form if result.form
          @contract = @form
          @errors = result.errors
        end

        def billing_failure_status(result)
          CONFLICT_STATUSES.include?(result.status) ? :conflict : :unprocessable_entity
        end

        def billing_failure_message(result)
          t(billing_reason_key(result.reason) || "admin_settings.flash.billing.command_invalid")
        end

        # Renders the HTML page (after the block assigns its state) or the JSON
        # error envelope for a failed billing command.
        def respond_billing_failure(result, template:, error: billing_failure_message(result))
          status = billing_failure_status(result)
          respond_to do |format|
            format.html do
              yield if block_given?
              flash.now[:alert] = error
              render template, status: status
            end
            format.json { render json: { status: result.status, reason: result.reason, error: error }, status: status }
          end
        end

        def render_subscription_failure(result, one_time: false)
          assign_billing_result(result)
          error = billing_failure_message(result)
          @one_time_open, @one_time_error = true, error if one_time
          respond_billing_failure(result, template: "admin/settings/billing/subscriptions/show", error: error) do
            assign_subscription_overview
          end
        end

        def redirect_subscription(key, **values)
          redirect_to admin_settings_billing_subscription_path(current_customer_id), status: :see_other,
                      notice: t("admin_settings.flash.subscriptions.#{key}", **values)
        end

        def redirect_to_paid_invoice(invoice)
          redirect_to admin_settings_billing_invoice_path(current_customer_id, invoice), status: :see_other,
                      notice: t("admin_settings.flash.billing.collection.succeeded")
        end

        # same-origin, not no-referrer: a no-referrer document makes the browser
        # send Origin: null on its non-Turbo form POSTs, which fails CSRF.
        def set_private_headers
          response.headers["Cache-Control"] = "no-store, private"
          response.headers["Referrer-Policy"] = "same-origin"
        end

        # One-time payment forms post either a nested one_time_payment hash or
        # top-level fields.
        def one_time_payment_params(*extra)
          source = params[:one_time_payment]
          source = params unless source.is_a?(ActionController::Parameters)
          source.permit(:provider, :openid, :authorize_renewal, *extra)
        end

        # The default saved method, when it can collect this invoice now.
        # Manual-collection invoices are never charged to a saved method.
        def chargeable_payment_method(invoice)
          return if invoice.effective_collection_mode == "manual"

          method = ::Billing::PaymentMethod.for_current_customer.default_method.first
          method if method && ::Billing::Providers.readiness_reason(payment_method: method, invoice: invoice).nil?
        end

        # Providers that can sign a renewal agreement while paying this invoice.
        def renewal_provider_keys(invoice)
          ::Billing::AvailableProviders.call(customer: invoice.customer, currency: invoice.currency, interval: invoice.renewal_interval)
                                       .select { |entry| entry[:setup_kind] == :pay_and_sign }.map { |entry| entry[:key] }
        end

        # A purchase's unpaid initial invoice belongs to the subscription checkout.
        # One purchase at a time: an unpaid checkout is resumed, not duplicated.
        def open_checkout_invoice
          return unless live_subscription&.status == "pending"

          live_subscription.invoices.where(purpose: "initial").where.not(status: %w[paid void]).first
        end

        def invoice_payment_path(invoice)
          return admin_settings_billing_checkout_path(current_customer_id, invoice) if invoice.purchase_checkout?

          admin_settings_billing_invoice_one_time_payment_path(current_customer_id, invoice)
        end

        def checkout_memo
          memo = session[CHECKOUT_SESSION_KEY]
          memo if memo.is_a?(Hash) && memo["customer_id"] == current_customer_id.to_s
        end

        def remember_checkout(invoice, payment_method)
          session[CHECKOUT_SESSION_KEY] = { "customer_id" => current_customer_id.to_s, "invoice_id" => invoice.id,
                                            "payment_method_id" => payment_method.id }
        end

        def forget_checkout = session.delete(CHECKOUT_SESSION_KEY)

        def valid_billing_request_key?(value)
          value.is_a?(String) && value.match?(::Billing::PlanChangePolicy::REQUEST_KEY)
        end
      end
    end
  end
end
