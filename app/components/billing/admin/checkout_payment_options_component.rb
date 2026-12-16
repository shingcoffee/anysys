# frozen_string_literal: true

module Billing
  module Admin
    # The checkout's payment choice: one radio card per Billing::CheckoutOptions
    # entry, explaining whether it is charged now only or kept for renewals,
    # and the button that places the order or pays it.
    class CheckoutPaymentOptionsComponent < ApplicationComponent
      include Presentation

      def initialize(options:, url:, method:, submit_label:, currency:, hidden: {}, error: nil, legend: true,
                     payment_required: true)
        @options = Array(options)
        @payment_required = payment_required
        @url = url
        @method = method
        @submit_label = submit_label
        @currency = currency
        @hidden = hidden
        @error = error
        @legend = legend
      end

      attr_reader :options, :url, :method, :submit_label, :currency, :hidden, :error, :legend, :payment_required

      def submittable? = options.any? || !payment_required

      def option_id(option) = "checkout_payment_#{option.key}"

      def option_label(option) = provider_label(option.saved? ? option.payment_method.provider : option.key)

      def option_detail(option) = option.payment_method&.display_label.presence

      def option_hint(option)
        I18n.t("settings_billing.checkout.options.#{option_kind(option)}", provider: option_label(option))
      end

      def option_kind(option)
        return "saved" if option.saved?
        return "pay_and_sign" if option.renewal == :pay_and_sign

        option.setup? ? "setup" : "one_time"
      end

      def option_icon(option) = option.saved? || option.key == "stripe" ? :credit_card : :banknotes
    end
  end
end
