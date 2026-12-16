# frozen_string_literal: true

module Payments
  module Member
    # Member return page after a wallet account vault: saved, still pending, or
    # failed. URLs are constructor props — no route helpers.
    #
    #   payment_method: Payments::PaymentMethod|nil
    #   provider_name:  String — gateway display name interpolated into copy
    #   status:         :saved | :pending | :failed
    #   confirm_url:    String — POST to re-check a pending vault
    #   back_url:       String — back to payment methods
    class WalletConfirmationComponent < ApplicationComponent
      include ::Member::UsesSiteChrome

      ALERT_TYPES = { saved: :success, pending: :warning, failed: :error }.freeze

      def initialize(payment_method:, provider_name:, status:, confirm_url:, back_url:)
        @payment_method = payment_method
        @provider_name = provider_name
        @status = status.to_sym
        @confirm_url = confirm_url
        @back_url = back_url
      end

      attr_reader :payment_method, :provider_name, :status, :confirm_url, :back_url

      def pending?
        status == :pending
      end

      def alert_type = ALERT_TYPES.fetch(outcome)
      def title_key = "comp_payments.member.wallet.#{outcome}_title"
      def body_key = "comp_payments.member.wallet.#{outcome}_body"

      private

      def outcome = ALERT_TYPES.key?(status) ? status : :failed
    end
  end
end
