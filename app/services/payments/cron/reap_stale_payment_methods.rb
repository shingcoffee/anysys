# frozen_string_literal: true

module Payments
  module Cron
    # Sweeps abandoned card-vault placeholder rows. VaultCard inserts a row with a
    # "pending:" token that the setup_intent.succeeded webhook later backfills with
    # the real PSP token. If the buyer abandons the flow (or the webhook never
    # lands), the row would otherwise linger as an unusable, unconfirmed card
    # forever. Rows still pending after STALE_AFTER are soft-removed and their
    # provider setup cancelled; an unreachable provider leaves the row for the
    # next sweep, while a refused cancel (the setup already ended) does not.
    class ReapStalePaymentMethods
      STALE_AFTER = 24.hours

      def self.perform(now: Time.current)
        Payments::PaymentMethod.unscoped_by_tenant
                               .active
                               .pending
                               .where(created_at: ..(now - STALE_AFTER))
                               .find_each { |pm| reap(pm) }
      end

      def self.reap(payment_method)
        Payments::Gateway.cancel_setup_intent(customer: payment_method.customer, payment_method: payment_method)
        payment_method.update!(status: "removed")
      rescue Payments::Errors::TransportError => e
        Rails.logger.warn("[payments.reap_stale_payment_methods] pm=#{payment_method.id} kept: #{e.message}")
      rescue Payments::Errors::Error => e
        Rails.logger.warn("[payments.reap_stale_payment_methods] pm=#{payment_method.id} cancel refused: #{e.class}: #{e.message}")
        payment_method.update!(status: "removed")
      end
      private_class_method :reap
    end
  end
end
