# frozen_string_literal: true

module Payments
  module Activities
    # Initiate a PayPal (wallet) vaulting flow via the gateway Setup Token API.
    #
    # Mirrors VaultCard: the cap is counted and the row reserved under the
    # member's row lock; the provider call stays outside the lock because
    # SQLite holds one database-wide write lock.
    #
    # Returns { approve_url:, payment_method: }.
    class VaultWallet
      MAX_PENDING_SETUPS = Payments::Activities::VaultCard::MAX_PENDING_SETUPS

      def self.call(...) = new(...).call

      def initialize(customer:, user:, provider:, return_url:, cancel_url:)
        @customer = customer
        @user = user
        @provider = provider.to_s
        @return_url = return_url
        @cancel_url = cancel_url
      end

      def call
        unless user.customer_id == customer.id
          raise Payments::Errors::TenantMismatch, "user does not belong to the supplied customer"
        end
        unless member_recurring_flow == :wallet
          raise Payments::Errors::Error, "provider #{provider} is not a wallet vault gateway"
        end

        payment_method = reserve!
        begin
          result = Payments::Gateway.start_wallet_setup(
            customer: customer, provider: provider,
            reference: "mpm-#{customer.id}-#{payment_method.id}",
            return_url: return_url, cancel_url: cancel_url
          )
        rescue StandardError
          payment_method.mark_removed!
          raise
        end

        payment_method.bind_setup!(result[:setup_id], psp_customer_id: result[:psp_customer_id])

        { approve_url: result[:approve_url], payment_method: payment_method }
      end

      private

      attr_reader :customer, :user, :provider, :return_url, :cancel_url

      def member_recurring_flow = Payments::Gateways.find(provider)&.member_recurring_flow

      def reserve!
        pending = Payments::PaymentMethod.where(customer_id: customer.id, user_id: user.id, provider: provider)
                                         .recent_pending_setups
        user.with_lock do
          if pending.count >= MAX_PENDING_SETUPS
            raise Payments::Errors::SetupLimitReached,
                  "member #{user.id} holds #{MAX_PENDING_SETUPS} unconfirmed wallet setups"
          end

          Payments::PaymentMethod.create!(
            customer:              customer,
            user_id:               user.id,
            provider:              provider,
            brand:                 provider,
            psp_payment_method_id: Payments::PaymentMethod.pending_token(SecureRandom.hex(8)),
            status:                "active"
          )
        end
      end
    end
  end
end
