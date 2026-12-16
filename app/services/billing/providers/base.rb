# frozen_string_literal: true

module Billing
  module Providers
    # Platform billing adapter for one provider, registered in
    # Billing::Providers::REGISTRY. Subclasses (through TokenAdapter or
    # AgreementAdapter) declare:
    #
    #   - `kind` — :token (vaulted payment token) or :agreement (PSP agreement)
    #   - `setup_kind` — :stripe_setup, :redirect or :pay_and_sign
    #   - `available?(currency:, interval:)` and `correlate(account:, payload:)`
    #   - instance `setup`, `query`, `payload_from_verified_event`,
    #     `assert_bound_authorization!`, `authorization_status`,
    #     `readiness_reason` and `revoke`
    #
    # The remaining hooks default to the no-op behaviour below.
    class Base
      class << self
        def default_charge_status = :unknown
        def not_found?(_payload, _error = nil) = false
        def token_attributes = {}
      end

      def initialize(payment_method)
        @method = payment_method
      end

      def persist_authorization_reference!(_reference); end

      def validate_identity!(_payload); end

      def psp_customer_id(_payload) = nil

      def apply_token!(_payload, _token); end

      def agreement_attributes(_payload) = {}

      # Runs inside the setup transaction after the reference is bound.
      def remember_approval!(_setup); end

      # The authorization GET's action. Must not write at the provider.
      def pending_action(return_url:) = nil
    end
  end
end
