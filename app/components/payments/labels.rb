# frozen_string_literal: true

module Payments
  # Display labels and badge variants shared by the payments components.
  # Values outside the known lists render as the raw key.
  module Labels
    PAYMENT_STATUS_VARIANTS = { "succeeded" => :success, "failed" => :danger, "pending" => :warning }.freeze
    SUBSCRIPTION_STATUS_VARIANTS = { "active" => :success, "pending_sign" => :warning, "paused" => :warning }.freeze

    private

    def label_for_provider(provider) = Payments::Gateways.display_name_for(provider)

    def label_for_payment_status(status)
      known_label(status, Payments::Payment::STATUSES, "comp_payments.transaction_table.statuses")
    end

    def variant_for_payment_status(status) = PAYMENT_STATUS_VARIANTS.fetch(status.to_s, :default)

    def label_for_subscription_status(status)
      known_label(status, Payments::Subscription::STATUSES, "comp_payments.member.subscriptions.statuses")
    end

    def variant_for_subscription_status(status) = SUBSCRIPTION_STATUS_VARIANTS.fetch(status.to_s, :default)

    def label_for_cycle(cycle)
      known_label(cycle, Payments::Subscription::CYCLES, "comp_payments.member.subscriptions.cycles")
    end

    def label_for_date(value)
      return I18n.t("common.labels.em_dash") if value.blank?

      I18n.l(value.respond_to?(:to_date) ? value.to_date : value, format: :long)
    end

    # "Name (email)", or whichever of the two is present.
    def label_for_member(user, blank: I18n.t("common.labels.em_dash"))
      return blank if user.blank?

      name = user.respond_to?(:display_name) ? user.display_name : nil
      email = user.respond_to?(:email) ? user.email : nil
      return "#{name} (#{email})" if name.present? && email.present? && name != email

      name.presence || email.presence || blank
    end

    def known_label(value, known, scope)
      key = value.to_s
      known.include?(key) ? I18n.t("#{scope}.#{key}") : key
    end
  end
end
