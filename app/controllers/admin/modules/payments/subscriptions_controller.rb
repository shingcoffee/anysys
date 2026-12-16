# frozen_string_literal: true

module Admin
  module Modules
    module Payments
      # Admin index/create/show of payments-managed member subscriptions.
      # Authorization + tenant context are enforced by RouteAuthorization
      # (admin/owner only under /:cid/admin/…); every query is customer-scoped.
      # Billing mandates (managed_by: billing) are never listed or mutated here.
      class SubscriptionsController < BaseController
        include ::Payments::SubscriptionPeriodPayments

        def index
          @subscriptions = scoped_subscriptions
                             .includes(:user, :payment_method)
                             .order(created_at: :desc)
                             .limit(100)
        end

        def new
          build_form
        end

        def create
          user = members.find(subscription_params[:user_id])
          payment_method = find_payment_method_for!(user)
          result = ::Payments::Activities::CreateSubscription.call(
            customer: current_customer,
            user: user,
            provider: subscription_params[:provider],
            plan_name: subscription_params[:plan_name],
            amount: subscription_params[:amount],
            cycle: subscription_params[:cycle],
            currency: subscription_params[:currency],
            payment_method: payment_method
          )
          if result.status == :created
            redirect_to admin_modules_payments_subscription_path(current_customer_id, result.subscription),
                        notice: t("comp_payments.flash.subscription_created")
          else
            build_form(step: :details, errors: result.errors, values: subscription_params.to_h)
            render :new, status: :unprocessable_entity
          end
        rescue ::Payments::Errors::CredentialsMissing
          build_form(step: :details, values: subscription_params.to_h)
          flash.now[:alert] = t("comp_payments.flash.subscription_create_unavailable")
          render :new, status: :unprocessable_entity
        end

        def show
          @subscription = scoped_subscriptions.find(params[:id])
          @payments = period_payments_for(@subscription)
        end

        private

        def members
          ::Authentication::User.for_current_customer.by_role(:member).by_name
        end

        def recurring_providers
          ::Payments::RecurringGateways.for(current_customer)
        end

        def build_form(step: nil, errors: nil, values: {})
          user = selected_member
          provider = selected_provider_class
          step ||= user && provider ? :details : :choose
          index_path = admin_modules_payments_subscriptions_path(current_customer_id)
          @form = ::Payments::Admin::SubscriptionFormComponent.new(
            step: step,
            url: step == :choose ? new_admin_modules_payments_subscription_path(current_customer_id) : index_path,
            back_url: index_path,
            members: members,
            providers: recurring_providers,
            selected_user: user,
            selected_provider: provider,
            payment_methods: token_payment_methods_for(user, provider),
            values: values.presence || { user_id: user&.id, provider: provider&.key },
            errors: errors
          )
        end

        def selected_member
          id = params[:user_id].presence || subscription_params[:user_id]
          return if id.blank?

          members.find_by(id: id)
        end

        def selected_provider_class
          key = params[:provider].presence || subscription_params[:provider]
          return if key.blank?

          recurring_providers.find { |gateway| gateway.key.to_s == key.to_s }
        end

        def token_payment_methods_for(user, provider)
          return [] unless user && provider
          return [] unless ::Payments::Contracts::Subscription::TOKEN_FLOWS.include?(provider.member_recurring_flow)

          ::Payments::PaymentMethod.for_current_customer.chargeable.commerce
                                   .where(user_id: user.id, provider: provider.key)
        end

        def find_payment_method_for!(user)
          id = subscription_params[:payment_method_id]
          return if id.blank?

          ::Payments::PaymentMethod.for_current_customer
                                   .where(user_id: user.id)
                                   .find(id)
        end

        def subscription_params
          params.fetch(:subscription, {}).permit(
            :user_id, :provider, :plan_name, :amount, :currency, :cycle, :payment_method_id
          )
        end

        def period_payments_for(subscription)
          subscription_period_payments(subscription).order(created_at: :desc).limit(20)
        end
      end
    end
  end
end
