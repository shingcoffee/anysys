# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      # Single-page checkout for buying a paid plan: review the order, choose how
      # to pay, finish the payment in place and see the confirmation. Placing
      # the order creates the pending subscription and its initial invoice; that
      # invoice identifies the checkout from then on.
      #
      # /:cid/admin/settings/billing/checkouts (admin URL area). Authorization is
      # enforced globally by RouteAuthorization; set_invoice scopes the lookup to
      # the current customer so a foreign id 404s.
      class CheckoutsController < BaseController
        include ::Billing::OneTimePaymentFlow
        include ::Billing::AuthorizationActions

        COLLECTED_STATUSES = %i[succeeded pending requires_action].freeze

        before_action :set_private_headers
        before_action :redirect_to_open_checkout, only: %i[new create]
        before_action :set_plan, only: %i[new create]
        before_action :set_invoice, except: %i[new create]

        def new
          @request_key = SecureRandom.uuid
          @coupon_code = params[:coupon].to_s.strip.presence
          @form = enrollment_form
          @form.validate(enrollment_attributes) if @coupon_code
          assign_order
        end

        def create
          permitted = params.require(:checkout).permit(:plan_code, :coupon_code, :request_key, :payment)
          @request_key = permitted[:request_key]
          @coupon_code = permitted[:coupon_code].to_s.strip.presence
          @form = enrollment_form
          valid = @form.validate(enrollment_attributes)
          assign_order
          option = @options.find { |candidate| candidate.key == permitted[:payment] }
          @payment_error = t("settings_billing.checkout.choose_payment") unless option || @quote.total_cents.zero?
          return render_order_failure(::Billing::Result.invalid(:validation_failed, form: @form)) unless valid && !@payment_error

          result = ::Billing::Activities::Purchase.call(customer: current_customer, plan: @plan, coupon: applied_coupon,
                                                        request_key: @request_key, collect: false)
          return redirect_subscription("subscribed", name: @plan.name) if result.status == :trialing
          return render_order_failure(result) unless result.invoice && %i[active awaiting_payment unchanged].include?(result.status)

          @invoice = result.invoice
          prepare_and_pay(option)
        end

        def show
          @collection = billing_invoice_collection(@invoice)
          return redirect_to_closed_checkout unless @invoice.paid? || checkout_open?

          @quote = ::Billing::CheckoutQuote.for_invoice(@invoice)
          assign_payment_state unless @invoice.paid?
        end

        # Pays an issued checkout with another of its payment options.
        def update
          return redirect_to_checkout if @invoice.paid?

          permitted = params.require(:checkout).permit(:payment, :request_key)
          @request_key = permitted[:request_key] if valid_billing_request_key?(permitted[:request_key])
          option = ::Billing::CheckoutOptions.for_invoice(@invoice).find { |candidate| candidate.key == permitted[:payment] }
          return redirect_to_checkout(alert: t("settings_billing.checkout.choose_payment")) unless option

          forget_checkout
          prepare_and_pay(option)
        end

        # Gives up an unpaid checkout so another plan can be chosen.
        def destroy
          result = ::Billing::Activities::AbandonCheckout.call(invoice: @invoice)
          return redirect_to_checkout(alert: billing_failure_message(result)) unless result.status == :cancelled

          forget_checkout
          redirect_subscription("checkout_cancelled")
        end

        # POST — confirms the payment method being saved for this checkout at
        # its provider, then charges it. Browser hints are ignored.
        def authorization
          method = authorizing_method
          return respond_to_checkout(status: :not_found) unless method

          result = method.active? ? ::Billing::Result.new(status: :active, payment_method: method) :
                                    ::Billing::PaymentAuthorization.confirm!(payment_method: method)
          case result.status
          when :active
            forget_checkout
            collect_with_saved_method(method)
          when :pending, :authorization_required
            respond_to_checkout(notice: t("admin_settings.flash.payment_methods.pending_authorization"), status: :accepted)
          else
            respond_to_checkout(alert: billing_failure_message(result), status: billing_failure_status(result))
          end
        end

        private

        def set_plan
          code = action_name == "create" ? params.dig(:checkout, :plan_code) : params[:plan]
          @plan = ::Billing::Plan.active.includes(:plan_limits).find_by(code: code.to_s)
          @currency = ::Billing::CurrencyResolver.for_customer(current_customer)
          return if @plan && purchasable?(@plan)

          redirect_to admin_settings_billing_subscription_path(current_customer_id), status: :see_other,
                      alert: t("settings_billing.checkout.unavailable")
        end

        def set_invoice
          @invoice = ::Billing::Invoice.for_current_customer.where(purpose: "initial").find(params[:id])
        end

        # Free trials and paid subscribers change plans on the subscription page.
        def purchasable?(plan)
          !plan.free_trial? && %w[USD CNY].include?(@currency) &&
            (live_subscription.nil? || (live_subscription.status == "trialing" && live_subscription.amount_cents.to_i.zero?))
        end

        def redirect_to_open_checkout
          invoice = open_checkout_invoice
          redirect_to admin_settings_billing_checkout_path(current_customer_id, invoice), status: :see_other if invoice
        end

        def enrollment_form
          ::Billing::Contracts::Subscribe.new(OpenStruct.new(plan_code: @plan.code, coupon_code: @coupon_code,
                                                             request_key: @request_key, currency: @currency))
        end

        def enrollment_attributes
          { plan_code: @plan.code, coupon_code: @coupon_code, currency: @currency, request_key: @request_key }
        end

        def applied_coupon
          return if @coupon_code.nil? || @form.errors[:coupon_code].any?

          @applied_coupon ||= ::Billing::Coupon.find_by(code: @coupon_code)
        end

        def assign_order
          @quote = ::Billing::CheckoutQuote.preview(plan: @plan, currency: @currency, customer: current_customer,
                                                   coupon: applied_coupon)
          @options = @quote.total_cents.zero? ? [] : ::Billing::CheckoutOptions.for_plan(customer: current_customer, plan: @plan, currency: @currency)
          @replaces_trial = live_subscription.present?
        end

        def render_order_failure(result)
          @form = result.form if result.form
          flash.now[:alert] = billing_failure_message(result) unless result.reason == :validation_failed
          render :new, status: billing_failure_status(result)
        end

        def checkout_open?
          @invoice.subscription.status == "pending" && %w[open uncollectible draft].include?(@invoice.status) &&
            @collection[:reason] != :request_expired
        end

        def redirect_to_closed_checkout
          redirect_to admin_settings_billing_subscription_path(current_customer_id), status: :see_other,
                      alert: t("settings_billing.checkout.closed")
        end

        def assign_payment_state
          @authorizing_method = authorizing_method
          if @authorizing_method && !@authorizing_method.active?
            @authorization_action = controlled_action(::Billing::PaymentAuthorization.action_for(
              payment_method: @authorizing_method, return_url: method_return_url(@authorizing_method)
            ), @authorizing_method)
          end
          @payment_action = ::Billing::OneTimePaymentAction.for(invoice: @invoice) ||
                            ::Billing::InvoicePaymentAction.for(invoice: @invoice)
          @saved_method_charging = saved_method_charging? unless @payment_action
          @pending_provider = pending_one_time_provider unless @payment_action
          @options = @collection[:can_pay_one_time] || @invoice.draft? ? ::Billing::CheckoutOptions.for_invoice(@invoice) : []
          @abandonable = !::Billing::Collector.unresolved?(@invoice)
          @request_key = SecureRandom.uuid
        end

        # The payment method this checkout is saving, while its memo lasts.
        def authorizing_method
          memo = checkout_memo
          return unless memo && memo["invoice_id"] == @invoice.id

          ::Billing::PaymentMethod.for_current_customer.where.not(status: "removed").find_by(id: memo["payment_method_id"])
        end

        def prepare_and_pay(option)
          prepared = ::Billing::Activities::PrepareSubscriptionOneTimeInvoice.call(customer: current_customer,
                                                                                    invoice_id: @invoice.id)
          return redirect_to_checkout if prepared.status == :succeeded || (prepared.status == :ready && option.nil?)
          return redirect_to_checkout(alert: billing_failure_message(prepared)) unless prepared.status == :ready

          @invoice = prepared.invoice
          if option.saved?
            collect_with_saved_method(option.payment_method)
          elsif option.setup?
            save_and_charge(option.key)
          else
            start_one_time_payment(provider: option.key, authorize_renewal: option.renewal == :pay_and_sign)
          end
        end

        # Saves the provider for renewals first, then charges it once active.
        def save_and_charge(provider)
          result = ::Billing::Activities::SetUpPaymentMethod.call(
            customer: current_customer, actor: current_user, provider: provider,
            request_key: @request_key || SecureRandom.uuid,
            return_url: admin_settings_billing_payment_methods_url(current_customer_id)
          )
          method = result.payment_method
          return collect_with_saved_method(method) if result.status == :active
          return redirect_to_checkout(alert: billing_failure_message(result)) unless %i[authorization_required pending].include?(result.status)

          remember_checkout(@invoice, method)
          action = controlled_action(result.action, method)
          return redirect_to action.fetch(:url), allow_other_host: true, status: :see_other if action&.fetch(:kind) == :redirect

          redirect_to_checkout
        end

        # The collector charges the default method, so the chosen one must become it first.
        def collect_with_saved_method(method)
          unless method.reload.is_default
            made = ::Billing::Activities::MakeDefaultPaymentMethod.call(customer: current_customer, payment_method: method)
            return respond_to_checkout(alert: billing_failure_message(made), status: billing_failure_status(made)) unless made.status == :active
          end
          result = ::Billing::Activities::CollectInvoice.call(invoice: @invoice, trigger: :recovery)
          message = t("admin_settings.flash.billing.collection.#{result.status}", default: billing_failure_message(result))
          if COLLECTED_STATUSES.include?(result.status) && result.reason != :in_flight
            respond_to_checkout(notice: message)
          else
            respond_to_checkout(alert: message)
          end
        end

        # JSON callers (the Stripe card widget) navigate to the checkout next,
        # so the outcome travels in the flash either way.
        def respond_to_checkout(notice: nil, alert: nil, status: :ok)
          respond_to do |format|
            format.html { redirect_to_checkout(notice: notice, alert: alert) }
            format.json do
              flash[:notice] = notice if notice
              flash[:alert] = alert if alert
              body = status.in?(%i[ok accepted]) ? { invoice_id: @invoice.id, checkout_url: absolute_url(current_checkout_path) } : { error: alert }
              render json: body, status: status
            end
          end
        end

        def redirect_to_checkout(notice: nil, alert: nil)
          redirect_to current_checkout_path, status: :see_other, notice: notice, alert: alert
        end

        def current_checkout_path = admin_settings_billing_checkout_path(current_customer_id, @invoice)
        def payment_page_path = current_checkout_path
        def paid_page_path = current_checkout_path

        def method_return_url(method) = authorization_admin_settings_billing_payment_method_url(current_customer_id, method)

        def render_payment_failure(result)
          respond_to do |format|
            format.html { redirect_to_checkout(alert: billing_failure_message(result)) }
            format.json do
              render json: { status: result.status, reason: result.reason, error: billing_failure_message(result) },
                     status: billing_failure_status(result)
            end
          end
        end
      end
    end
  end
end
