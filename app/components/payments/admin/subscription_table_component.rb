# frozen_string_literal: true

module Payments
  module Admin
    # Admin index of member subscriptions. URLs are constructor props so this
    # component never calls route helpers for routes that may not exist yet.
    #
    #   subscriptions: Array<Payments::Subscription>
    #   show_url_for:  Proc — called with (subscription) → String show URL
    #   new_url:       String — "New subscription" destination
    class SubscriptionTableComponent < ApplicationComponent
      include CurrencyFormatting
      include Payments::Labels

      def initialize(subscriptions:, show_url_for:, new_url:)
        @subscriptions = Array(subscriptions)
        @show_url_for = show_url_for
        @new_url = new_url
      end

      attr_reader :subscriptions, :show_url_for, :new_url

      def show_url(subscription)
        show_url_for.call(subscription)
      end

      def formatted_amount(subscription)
        format_money(subscription.amount, subscription.currency)
      end

      def member_label(subscription) = label_for_member(subscription.user)
      def provider_label(provider) = label_for_provider(provider)
      def cycle_label(subscription) = label_for_cycle(subscription.cycle)
      def status_variant(status) = variant_for_subscription_status(status)
      def status_label(status) = label_for_subscription_status(status)
      def date_label(value) = label_for_date(value)
    end
  end
end
