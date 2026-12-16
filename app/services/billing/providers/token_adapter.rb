# frozen_string_literal: true

module Billing
  module Providers
    # Collects with a platform-owned vault token bound to the tenant. Subclasses
    # declare `gateway`, the Payments gateway class that vaults the token.
    class TokenAdapter < Base
      class << self
        def kind = :token

        def available?(currency:, interval:)
          gateway.supported_currencies.map(&:upcase).include?(currency.to_s.upcase)
        end
      end

      def readiness_reason(mandate:, invoice:, interval:)
        token = mandate.payment_method
        :mandate_incomplete unless token&.chargeable? && @method.owns_vault_token?(token, owner_id: @method.merchant_account.customer_id)
      end
    end
  end
end
