# frozen_string_literal: true

module Admin
  module Settings
    module Billing
      class PaymentMethodsController < BaseController
        include ::Billing::AuthorizationActions

        RESULT_STATUSES = %i[active authorization_required pending unchanged].freeze

        before_action :set_payment_method, only: %i[destroy make_default authorization confirmation]
        before_action :set_private_headers, only: %i[index create setup_intent authorization confirmation]

        def index
          if valid_billing_request_key?(params[:authorization_request_key])
            method = ::Billing::PaymentMethod.for_current_customer.find_by!(request_key: params[:authorization_request_key])
            return redirect_to authorization_admin_settings_billing_payment_method_path(current_customer_id, method),
                               status: :see_other
          end

          assign_index
        end

        def create
          prepare_method(payment_method_params[:provider])
        end

        def setup_intent
          prepare_method("stripe")
        end

        # The provider return is display-only. Query-string token/intent hints
        # cannot activate the method, and this GET never reconciles at the PSP.
        # A method being authorized for a checkout returns to that checkout.
        def authorization
          memo = checkout_memo
          if request.format.html? && memo && memo["payment_method_id"] == @payment_method.id
            return redirect_to admin_settings_billing_checkout_path(current_customer_id, memo["invoice_id"]), status: :see_other
          end

          @authorization_action = controlled_action(::Billing::PaymentAuthorization.action_for(
            payment_method: @payment_method,
            return_url: authorization_admin_settings_billing_payment_method_url(current_customer_id, @payment_method)
          ), @payment_method)
          assign_authorization
          respond_to do |format|
            format.html { render :authorization }
            format.json { render json: method_payload(@payment_method.status, @authorization_action) }
          end
        end

        def confirmation
          # Queries the exact persisted authorization_reference/account and
          # passes provider-verified evidence to confirm!. Browser hints are ignored.
          respond_method_result(::Billing::PaymentAuthorization.confirm!(payment_method: @payment_method))
        end

        def destroy
          result = ::Billing::Activities::RemovePaymentMethod.call(payment_method: @payment_method)
          return render_method_failure(result) unless %i[removed unchanged pending].include?(result.status)

          key = result.payment_method&.revocation_state == "pending" || result.status == :pending ? "revocation_pending" : "removed"
          redirect_to admin_settings_billing_payment_methods_path(current_customer_id), status: :see_other,
                      notice: t("admin_settings.flash.payment_methods.#{key}")
        end

        def make_default
          result = ::Billing::Activities::MakeDefaultPaymentMethod.call(customer: current_customer, payment_method: @payment_method)
          return render_method_failure(result) unless %i[updated saved active unchanged].include?(result.status)

          redirect_to admin_settings_billing_payment_methods_path(current_customer_id), status: :see_other,
                      notice: t("admin_settings.flash.payment_methods.default_updated")
        end

        private

        def assign_index
          assign_billing_methods
          @payment_methods = paginate_billing(@payment_methods)
          @payment_method_readiness = @payment_methods.to_h do |method|
            [method.id, billing_method_readiness(method, currency: @currency, provider_options: @provider_options)]
          end
          @request_key = params.permit(:request_key)[:request_key] || SecureRandom.uuid unless instance_variable_defined?(:@request_key)
          @form ||= ::Billing::Contracts::PaymentMethod.new(OpenStruct.new(provider: nil, request_key: @request_key))
          @contract = @form
        end

        def prepare_method(provider)
          @request_key = payment_method_params[:request_key]
          @form = ::Billing::Contracts::PaymentMethod.new(OpenStruct.new(provider: provider, request_key: @request_key))
          unless valid_billing_request_key?(@request_key)
            @form.errors.add(:request_key, t("admin_settings.errors.validations.billing_request_key"))
            return render_method_failure(::Billing::Result.invalid(:billing_request_key, form: @form))
          end

          respond_method_result(::Billing::Activities::SetUpPaymentMethod.call(
            customer: current_customer, actor: current_user, provider: provider, request_key: @request_key,
            return_url: admin_settings_billing_payment_methods_url(current_customer_id)
          ))
        end

        def respond_method_result(result)
          assign_billing_result(result)
          return render_method_failure(result) unless RESULT_STATUSES.include?(result.status)

          @payment_method = result.payment_method || @payment_method
          assign_authorization
          @authorization_action = controlled_action(result.action, @payment_method)
          if result.action && !@authorization_action
            return render_method_failure(::Billing::Result.invalid(:authorization_action_invalid))
          end

          respond_to do |format|
            format.json do
              render json: method_payload(result.status, @authorization_action),
                     status: result.status == :pending ? :accepted : :ok
            end
            format.html do
              if @authorization_action&.fetch(:kind) == :redirect
                redirect_to @authorization_action.fetch(:url), allow_other_host: true, status: :see_other
              elsif @authorization_action
                render :authorization, status: :ok
              else
                key = result.status == :active ? "authorized" : "pending_authorization"
                redirect_to admin_settings_billing_payment_methods_path(current_customer_id), status: :see_other,
                            notice: t("admin_settings.flash.payment_methods.#{key}")
              end
            end
          end
        end

        def method_payload(status, action)
          payload = { payment_method_id: @payment_method.id, status: status, confirmation_url: @confirmation_url, action: action }
          payload[:client_secret] = action[:client_secret] if action&.fetch(:kind) == :stripe_setup
          payload
        end

        def assign_authorization
          @subscription = live_subscription
          @currency = billing_currency
          @provider_options = ::Billing::PresentationFacts.provider_options(customer: current_customer, currency: @currency)
                                                         .select { |option| option.fetch(:key) == @payment_method.provider }
          @confirmation_url = confirmation_admin_settings_billing_payment_method_url(current_customer_id, @payment_method)
          @request_key = @payment_method.request_key
        end

        def render_method_failure(result)
          assign_billing_result(result)
          respond_billing_failure(result, template: :index) { assign_index }
        end

        def set_payment_method
          @payment_method = ::Billing::PaymentMethod.for_current_customer.find(params[:id])
        end

        def payment_method_params
          params.require(:billing_payment_method).permit(:provider, :request_key)
        end
      end
    end
  end
end
