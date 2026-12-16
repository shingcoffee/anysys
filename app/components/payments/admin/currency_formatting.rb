# frozen_string_literal: true

module Payments
  module Admin
    # Shared amount-display logic for admin payment tables.
    module CurrencyFormatting
      private

      # currency may be nil (e.g. an order lookup came back empty); falls back to CNY.
      def format_money(amount, currency)
        Payments::Money.format(amount, currency.presence || "CNY")
      end
    end
  end
end
