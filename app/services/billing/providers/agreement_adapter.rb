# frozen_string_literal: true

module Billing
  module Providers
    # Collects through a monthly CNY agreement the PSP holds for the tenant.
    class AgreementAdapter < Base
      class << self
        def kind = :agreement

        def available?(currency:, interval:)
          currency.to_s.upcase == "CNY" && interval.to_s == "monthly"
        end
      end

      def readiness_reason(mandate:, invoice:, interval:)
        :mandate_incomplete if mandate.psp_agreement_id.blank?
      end

      def revoke
        mandate = @method.payments_subscription
        return if mandate.psp_agreement_id.blank?

        Payments::Gateway.cancel_subscription(customer: Providers.platform, subscription: mandate, merchant_account: @method.merchant_account)
      end
    end
  end
end
