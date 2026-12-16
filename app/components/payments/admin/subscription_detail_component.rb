# frozen_string_literal: true

module Payments
  module Admin
    # Admin show page for one member subscription: summary, recent payments,
    # and cancel (when the subscription is still live).
    #
    #   subscription: Payments::Subscription
    #   payments:     Array<Payments::Payment>
    #   cancel_url:   String — POST cancel endpoint
    #   back_url:     String — back to the index
    class SubscriptionDetailComponent < ApplicationComponent
      include CurrencyFormatting
      include Payments::Labels

      def initialize(subscription:, payments:, cancel_url:, back_url:)
        @subscription = subscription
        @payments = Array(payments)
        @cancel_url = cancel_url
        @back_url = back_url
      end

      attr_reader :subscription, :payments, :cancel_url, :back_url

      def cancellable? = subscription.live?

      def formatted_amount
        format_money(subscription.amount, subscription.currency)
      end

      def formatted_payment_amount(payment)
        format_money(payment.amount, payment.payment_order&.currency || subscription.currency)
      end

      def member_label = label_for_member(subscription.user)
      def provider_label = label_for_provider(subscription.provider)
      def cycle_label = label_for_cycle(subscription.cycle)
      def status_variant = variant_for_subscription_status(subscription.status)
      def status_label = label_for_subscription_status(subscription.status)
      def payment_status_label(status) = label_for_payment_status(status)
      def payment_status_variant(status) = variant_for_payment_status(status)
      def date_label(value) = label_for_date(value)

      def datetime_label(value)
        value.present? ? I18n.l(value, format: :long) : I18n.t("common.labels.em_dash")
      end

      def agreement_id
        subscription.psp_agreement_id.presence || subscription.agreement_code.presence
      end

      def payment_method_label
        subscription.payment_method&.display_label.presence || I18n.t("common.labels.em_dash")
      end
    end
  end
end
