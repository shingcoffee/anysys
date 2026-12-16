# frozen_string_literal: true

module Member
  module Payments
    # Shared gate for member payment self-service: every action 404s unless
    # the tenant has the Payments module enabled. Not a preview surface.
    class BaseController < Member::BaseController
      before_action :require_payments_module!

      private

      def require_payments_module!
        head :not_found unless FeatureModules::Payment::Registration.enabled_for?(current_customer.id)
      end

      # Resolved through the SAME (customer, provider, mode) lookup
      # Payments::Gateway uses to mint the SetupIntent / PaymentIntent
      # (CredentialResolver's default mode tracks Rails.env.production?). A tenant
      # may have both a sandbox and a production Stripe account active at once;
      # a key from the other mode would make Stripe.js reject the client_secret.
      def stripe_publishable_key
        ::Payments::CredentialResolver.call(customer: current_customer, provider: "stripe")
                                       .credential(:publishable_key)
      rescue ::Payments::Errors::CredentialsMissing
        nil
      end
    end
  end
end
