# frozen_string_literal: true

module Payments
  # Stimulus mount attributes for the shared payments widgets, for
  # `tag.div(data: ...)`: "controller" plus one "<controller>-<name>-value" per
  # value. Keys are strings so Rails keeps the `--` namespace separator. A known
  # controller also gets its translated messages, in the locale of the call;
  # explicit values win over them.
  #
  #   Payments::WidgetData.for("payments--stripe-card", publishable_key: key, result_url: url)
  #   # => { "controller" => "payments--stripe-card",
  #   #      "payments--stripe-card-unavailable-text-value" => "…", …,
  #   #      "payments--stripe-card-publishable-key-value" => key, … }
  module WidgetData
    QR_STATUSES = %i[pending succeeded failed closed].freeze

    MESSAGES = {
      "payments--stripe-card" => {
        unavailable_text: "comp_payments.shared.stripe_unavailable",
        unexpected_error: "comp_payments.stripe.unexpected_error",
        setup_intent_failed: "comp_payments.stripe.setup_intent_failed",
        missing_client_secret: "comp_payments.stripe.missing_client_secret",
        missing_payment_method: "comp_payments.stripe.missing_payment_method",
        server_error: "comp_payments.stripe.server_error",
        processing_text: "comp_payments.stripe.processing"
      },
      "payments--paypal-buttons" => {
        sdk_error: "comp_payments.paypal.sdk_error",
        cancelled_text: "comp_payments.paypal.cancelled",
        error_text: "comp_payments.paypal.error"
      },
      "payments--qr-poll" => {
        status_prefix: "comp_payments.result.status_prefix",
        status_labels: -> { QR_STATUSES.index_with { |status| I18n.t("comp_payments.result.statuses.#{status}") }.to_json }
      }
    }.freeze

    def self.for(controller, **values)
      messages(controller).merge(values).each_with_object("controller" => controller) do |(name, value), data|
        data["#{controller}-#{name.to_s.dasherize}-value"] = value
      end
    end

    def self.messages(controller)
      MESSAGES.fetch(controller, {}).transform_values { |key| key.respond_to?(:call) ? key.call : I18n.t(key) }
    end
  end
end
