# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::WidgetData do
  describe ".for" do
    it "builds a string-keyed Stimulus mount with one value attribute per value" do
      data = described_class.for("payments--jsapi-invoker", provider: "alipay", result_url: "/r")

      expect(data).to eq(
        "controller" => "payments--jsapi-invoker",
        "payments--jsapi-invoker-provider-value" => "alipay",
        "payments--jsapi-invoker-result-url-value" => "/r"
      )
    end

    it "adds the Stripe card messages in the current locale" do
      data = I18n.with_locale(:"zh-CN") { described_class.for("payments--stripe-card", publishable_key: "pk_1") }

      expect(data["payments--stripe-card-publishable-key-value"]).to eq("pk_1")
      described_class::MESSAGES.fetch("payments--stripe-card").each do |name, key|
        attribute = "payments--stripe-card-#{name.to_s.dasherize}-value"
        expect(data[attribute]).to eq(I18n.t(key, locale: :"zh-CN"))
      end
    end

    it "adds the PayPal button messages without the Stripe ones" do
      data = described_class.for("payments--paypal-buttons", client_id: "AY")

      expect(data).to include(
        "payments--paypal-buttons-sdk-error-value" => I18n.t("comp_payments.paypal.sdk_error"),
        "payments--paypal-buttons-cancelled-text-value" => I18n.t("comp_payments.paypal.cancelled"),
        "payments--paypal-buttons-error-text-value" => I18n.t("comp_payments.paypal.error"),
        "payments--paypal-buttons-client-id-value" => "AY"
      )
      expect(data).not_to have_key("payments--paypal-buttons-unavailable-text-value")
    end

    it "adds the QR poll status prefix and labels JSON" do
      data = described_class.for("payments--qr-poll", status_url: "/s")

      expect(data["payments--qr-poll-status-prefix-value"]).to eq(I18n.t("comp_payments.result.status_prefix"))
      expect(JSON.parse(data["payments--qr-poll-status-labels-value"])).to eq(
        %w[pending succeeded failed closed].index_with { |status| I18n.t("comp_payments.result.statuses.#{status}") }
      )
    end

    it "lets an explicit value override a default message" do
      data = described_class.for("payments--stripe-card", processing_text: "Hold on")

      expect(data["payments--stripe-card-processing-text-value"]).to eq("Hold on")
    end
  end
end
