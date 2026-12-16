# frozen_string_literal: true

require "ostruct"

module Payments
  module Activities
    # Member-initiated recurring enrollment. Token flows (:card_vault / :wallet)
    # activate immediately against a vaulted method; :pay_and_sign writes a
    # pending_sign row the member later signs via StartAgreementSignup.
    class CreateSubscription
      Result = Data.define(:status, :subscription, :errors)

      # Already billing. A second POST must not insert another row or call the
      # gateway again. pending_sign is not settled.
      SETTLED_STATUSES = %w[active paused].freeze
      TOKEN_FLOWS = Payments::Contracts::Subscription::TOKEN_FLOWS

      def self.call(...) = new(...).call

      def initialize(customer:, user:, provider:, plan_name:, amount:, cycle:, currency:, payment_method: nil)
        @customer = customer
        @user = user
        @provider = provider.to_s
        @plan_name = plan_name
        @amount = amount
        @cycle = cycle
        @currency = currency
        @payment_method = payment_method
      end

      def call
        contract = Payments::Contracts::Subscription.new(OpenStruct.new)
        return invalid(contract) unless contract.validate(contract_attrs)

        @currency = contract.currency.to_s.downcase
        @amount = contract.amount

        case member_recurring_flow
        when :pay_and_sign then create_agreement_subscription(contract)
        when *TOKEN_FLOWS then create_token_subscription
        else invalid(contract)
        end
      end

      private

      attr_reader :customer, :user, :provider, :plan_name, :amount, :cycle, :currency, :payment_method

      def contract_attrs
        {
          customer: customer, user: user, provider: provider, plan_name: plan_name,
          amount: amount, cycle: cycle, currency: currency, payment_method: payment_method
        }
      end

      def member_recurring_flow = Payments::Gateways.find(provider)&.member_recurring_flow

      def invalid(contract)
        Result.new(status: :invalid, subscription: nil, errors: contract.errors)
      end

      def created(subscription)
        Result.new(status: :created, subscription: subscription, errors: nil)
      end

      def create_agreement_subscription(contract)
        user.with_lock do
          return invalid(contract) unless contract.validate(contract_attrs)

          created(Payments::Subscription.create!(
            customer_id: customer.id, user_id: user.id, provider: provider,
            plan_name: contract.plan_name, amount: contract.amount, cycle: contract.cycle,
            currency: contract.currency.to_s.downcase, status: "pending_sign",
            agreement_code: Payments::Subscription.generate_agreement_code,
            external_ref: generate_external_ref
          ))
        end
      end

      def create_token_subscription
        # Serialize on the vaulted method so two overlapping POSTs cannot each
        # insert an active subscription and let ChargeDueSubscriptions collect
        # twice for the same plan on the same token.
        subscription = payment_method.with_lock do
          unless payment_method.customer_id == customer.id && payment_method.user_id == user.id &&
                 !payment_method.billing_token?
            raise Payments::Errors::TenantMismatch, "payment method does not belong to the supplied member"
          end
          existing = matching_live_subscription
          if existing && SETTLED_STATUSES.include?(existing.status)
            existing
          else
            existing || Payments::Subscription.create!(
              customer_id: customer.id, user_id: user.id, provider: payment_method.provider,
              payment_method_id: payment_method.id, plan_name: plan_name,
              amount: amount, cycle: cycle, currency: currency,
              status: "pending_sign", external_ref: generate_external_ref
            )
          end
        end

        return created(subscription) if SETTLED_STATUSES.include?(subscription.status)

        created(activate_subscription!(subscription))
      end

      def matching_live_subscription
        Payments::Subscription.live.where(
          customer_id:       customer.id,
          user_id:           user.id,
          payment_method_id: payment_method.id,
          plan_name:         plan_name,
          amount:            amount,
          cycle:             cycle,
          currency:          currency
        ).order(:id).first
      end

      def activate_subscription!(subscription)
        begin
          Payments::Gateway.subscribe(customer: customer, subscription: subscription)
        rescue Payments::Errors::CredentialsMissing
          subscription.with_lock { subscription.destroy! if subscription.status == "pending_sign" }
          raise
        end

        # first_charge_at now: ChargeDueSubscriptions collects the first period
        # on the next tick. Agreement enrollments omit this so signup pays period 1.
        subscription.mark_active!(psp_agreement_id: nil, at: Time.current, first_charge_at: Time.current)
        subscription
      end

      def generate_external_ref
        Payments::OutTradeNo.generate(prefix: "ms", customer_id: customer.id)
      end
    end
  end
end
