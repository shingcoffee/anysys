# frozen_string_literal: true

module Admin
  module Modules
    module Payments
    # Shared base for payments admin controllers.
    #
    # Enforces:
    #   - Tenant context from the :customer_id route param.
    #   - Devise authentication (must be signed in).
    #   - Role gate: only admin or owner users of the current tenant are allowed.
    #
    # Subclasses inherit these before_actions automatically and can focus on
    # their resource-specific behaviour.
    class BaseController < ApplicationController
      dashboard_menu_item :payments

      before_action :require_payments_module!

      private

      def require_payments_module!
        head :not_found unless FeatureModules::Payment::Registration.enabled_for?(current_customer.id)
      end

      # Billing mandates (managed_by: billing) are never listed or mutated here.
      def scoped_subscriptions
        ::Payments::Subscription.for_current_customer.payments_managed
      end
    end
    end
  end
end
