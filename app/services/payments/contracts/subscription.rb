# frozen_string_literal: true

require "reform/form"

module Payments
  module Contracts
    # Validates member-initiated recurring enrollment. Token flows
    # (:card_vault / :wallet) require a chargeable vaulted method;
    # :pay_and_sign forbids one and may cap live agreements.
    class Subscription < Reform::Form
      include Payments::Contracts::NormalizesAmount

      PLAN_NAME_MAX = 127
      TOKEN_FLOWS = %i[card_vault wallet].freeze

      property :plan_name
      property :amount
      property :cycle
      property :currency
      property :provider
      property :customer, virtual: true
      property :user, virtual: true
      property :payment_method, virtual: true

      validates :plan_name, presence: true, length: { maximum: PLAN_NAME_MAX }
      validates :amount, numericality: { greater_than: 0 }
      validates :cycle, inclusion: { in: Payments::Subscription::CYCLES }
      validates :currency, presence: true
      validates :provider, presence: true

      validate :provider_recurring_available
      validate :user_is_member_of_customer
      validate :currency_supported_by_gateway
      validate :cycle_supported_by_gateway
      validate :token_payment_method
      validate :agreement_constraints

      private

      def provider_recurring_available
        return if provider.blank? || customer.blank?

        keys = Payments::RecurringGateways.for(customer).map { |gateway| gateway.key.to_s }
        errors.add(:provider, :recurring_unavailable) unless keys.include?(provider.to_s)
      end

      def user_is_member_of_customer
        return if user.respond_to?(:member?) && user.member? && customer && user.customer_id == customer.id

        errors.add(:user, :member_invalid)
      end

      def currency_supported_by_gateway
        return if provider.blank? || currency.blank?
        return if errors.added?(:currency, :currency_unsupported)

        supported = gateway&.supported_currencies || []
        errors.add(:currency, :currency_unsupported) unless supported.include?(currency.to_s.downcase)
      end

      def cycle_supported_by_gateway
        return if provider.blank? || cycle.blank? || gateway.nil?

        errors.add(:cycle, :cycle_unsupported) unless gateway.recurring_cycles.include?(cycle.to_s)
      end

      def token_payment_method
        return if provider.blank? || !token_flow?

        if payment_method.blank?
          errors.add(:payment_method, :blank)
          return
        end

        errors.add(:payment_method, :payment_method_invalid) unless chargeable_token_for_member?
      end

      def agreement_constraints
        return unless agreement_flow?

        errors.add(:payment_method, :payment_method_invalid) if payment_method.present?
        errors.add(:user, :live_subscription_exists) if live_agreement_cap_reached?
      end

      def chargeable_token_for_member?
        payment_method.chargeable? &&
          customer && user &&
          payment_method.customer_id == customer.id &&
          payment_method.user_id == user.id &&
          payment_method.provider.to_s == provider.to_s &&
          !payment_method.billing_token?
      end

      def live_agreement_cap_reached?
        cap = gateway&.live_agreements_per_member
        return false unless cap && user && customer

        Payments::Subscription.unscoped_by_tenant.payments_managed.live
                              .where(customer_id: customer.id, user_id: user.id, provider: provider.to_s)
                              .count >= cap
      end

      def token_flow? = TOKEN_FLOWS.include?(member_flow)
      def agreement_flow? = member_flow == :pay_and_sign
      def member_flow = gateway&.member_recurring_flow

      def gateway
        return @gateway if defined?(@gateway)

        @gateway = Payments::Gateways.find(provider)
      end
    end
  end
end
