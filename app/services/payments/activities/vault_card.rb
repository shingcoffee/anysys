# frozen_string_literal: true

module Payments
  module Activities
    # Initiate a card-vaulting flow via the gateway's SetupIntent API.
    #
    # Steps:
    #   1. Resolve the active gateway for the given provider/customer.
    #   2. Call gateway#vault_card to create a PSP Customer + SetupIntent.
    #   3. Persist a Payments::PaymentMethod row (status "active") with the
    #      returned psp_customer_id. brand/last4/exp are backfilled later
    #      when the setup_intent.succeeded webhook fires.
    #
    # A member's newest live unconfirmed setup is resumed rather than minting
    # another provider SetupIntent; past MAX_PENDING_SETUPS live ones, new
    # setups are refused until the reaper retires them.
    #
    # Returns { client_secret:, payment_method: }.
    class VaultCard
      MAX_PENDING_SETUPS = 3

      def self.call(customer:, user:, provider:, return_url:)
        pending = Payments::PaymentMethod.where(customer_id: customer.id, user_id: user.id, provider: provider)
                                         .active.pending
                                         .where(created_at: Payments::Cron::ReapStalePaymentMethods::STALE_AFTER.ago..)
                                         .order(created_at: :desc, id: :desc)
        newest = pending.first
        if newest&.psp_customer_id.present? && (secret = resumable_secret(customer, newest))
          return { client_secret: secret, payment_method: newest }
        end

        payment_method = reserve!(customer, user, provider, pending)
        begin
          result = Payments::Gateway.vault_card(
            customer: customer,
            user:     user,
            provider: provider,
            return_url: return_url
          )
        rescue StandardError
          payment_method.mark_removed!
          raise
        end

        # Bound to the SetupIntent id when the gateway returns one so
        # setup_intent.succeeded can backfill THIS row, not the oldest
        # pending card for the same Stripe customer.
        if (setup_intent_id = result[:setup_intent_id].presence)
          payment_method.psp_payment_method_id = "#{Payments::PaymentMethod::PENDING_TOKEN_PREFIX}#{setup_intent_id}"
        end
        payment_method.update!(psp_customer_id: result[:psp_customer_id])

        { client_secret: result[:client_secret], payment_method: payment_method }
      end

      # The cap is counted and the row reserved under the member's row lock,
      # so concurrent setups cannot all pass it; the provider call stays
      # outside the lock because SQLite holds one database-wide write lock.
      def self.reserve!(customer, user, provider, pending)
        user.with_lock do
          if pending.count >= MAX_PENDING_SETUPS
            raise Payments::Errors::SetupLimitReached, "member #{user.id} holds #{MAX_PENDING_SETUPS} unconfirmed card setups"
          end

          Payments::PaymentMethod.create!(
            customer:              customer,
            user_id:               user.id,
            provider:              provider,
            psp_payment_method_id: "#{Payments::PaymentMethod::PENDING_TOKEN_PREFIX}#{SecureRandom.hex(8)}",
            status:                "active"
          )
        end
      end
      private_class_method :reserve!

      def self.resumable_secret(customer, payment_method)
        Payments::Gateway.resume_setup_intent(customer: customer, payment_method: payment_method)
      rescue Payments::Errors::Error => e
        Rails.logger.warn("[payments.vault_card] resume pm=#{payment_method.id}: #{e.class}: #{e.message}")
        nil
      end
      private_class_method :resumable_secret
    end
  end
end
