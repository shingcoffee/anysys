# frozen_string_literal: true

module Payments
  # Member-flow gateways that can start a recurring agreement for this customer:
  # eligible, declare :recurring, expose a member_recurring_flow, and
  # recurring_ready? for the resolved account.
  module RecurringGateways
    def self.for(customer, currency: nil)
      Payments::EligibleGateways.for(customer, currency: currency).select do |gateway|
        next false unless gateway.capabilities.include?(:recurring)
        next false if gateway.member_recurring_flow.nil?

        account = Payments::CredentialResolver.call(customer: customer, provider: gateway.key)
        gateway.recurring_ready?(account)
      rescue Payments::Errors::CredentialsMissing
        false
      end
    end
  end
end
