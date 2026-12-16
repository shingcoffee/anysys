# frozen_string_literal: true

module Payments
  module Member
    # Member self-service: lists the member's own recurring subscription plans.
    #
    # All URLs are passed as constructor props — no route helpers are called
    # inside this component, so specs can pass plain strings.
    #
    # Props:
    #   subscriptions:  Array<Payments::Subscription>
    #   cancel_url_for: Proc/Method — called with (subscription) → String cancel URL
    #   sign_url_for:   Proc/Method — called with (subscription) → String|nil sign URL
    class SubscriptionsComponent < ApplicationComponent
      include ::Member::UsesSiteChrome
      include Payments::Labels

      attr_reader :subscriptions, :cancel_url_for, :publishable_key, :sign_url_for

      # recovery_for: Proc/Method — called with (subscription) → nil, or
      #   { client_secret: } when the sub is paused awaiting on-session SCA.
      # publishable_key: Stripe publishable key for the SCA-recovery widget.
      def initialize(subscriptions:, cancel_url_for:, recovery_for: ->(_s) { nil },
                     publishable_key: nil, sign_url_for: ->(_s) { nil })
        @subscriptions   = subscriptions
        @cancel_url_for  = cancel_url_for
        @recovery_for    = recovery_for
        @publishable_key = publishable_key
        @sign_url_for    = sign_url_for
      end

      def any_subscriptions?
        subscriptions.any?
      end

      def cycle_label(sub) = label_for_cycle(sub.cycle)

      def status_badge_class(sub)
        BadgeComponent::VARIANTS.fetch(variant_for_subscription_status(sub.status))
      end

      def status_label(sub) = label_for_subscription_status(sub.status)

      def cancel_url(sub)
        cancel_url_for.call(sub)
      end

      def cancellable?(sub)
        !Payments::Subscription::TERMINAL_STATUSES.include?(sub.status.to_s)
      end

      # Returns the on-session SCA recovery context for a paused subscription
      # ({ client_secret: }), or nil when there is nothing to recover.
      def recovery(sub)
        @recovery_for.call(sub)
      end

      # Format amount as decimal with currency code, e.g. "29.99 USD"
      def amount_label(sub)
        amount = Payments::Money.new(sub.amount, sub.currency).decimal_string
        "#{amount} #{sub.currency.to_s.upcase}"
      end

      def next_charge_label(sub)
        return I18n.t("common.labels.em_dash") if sub.next_charge_at.blank?

        I18n.l(sub.next_charge_at.to_date, format: :long)
      end

      def provider_label(sub) = label_for_provider(sub.provider)

      def sign_url(sub)
        sign_url_for.call(sub)
      end

      def pending_sign?(sub)
        sub.status.to_s == "pending_sign" && sign_url(sub).present?
      end
    end
  end
end
