# frozen_string_literal: true

module Payments
  # Renders a scannable QR code for desktop-initiated payments
  # (WeChat "Native" mode or Alipay page/qr mode). Paired with the
  # `payments--qr-poll` Stimulus controller which polls status and
  # redirects on completion.
  class QrCodeComponent < ApplicationComponent
    def initialize(payment:)
      @payment  = payment
      @code_url = payment.prepay_payload["code_url"] || payment.prepay_payload["qr_code"]
    end

    attr_reader :payment, :code_url

    def qr_provider_label = Payments::Gateways.display_name_for(payment.provider)

    def qr_svg = Payments::QrSvg.render(code_url)

    def poll_data
      Payments::WidgetData.for(
        "payments--qr-poll",
        status_url: helpers.payment_status_path(customer_id: helpers.params[:customer_id], id: payment.out_trade_no),
        result_url: helpers.payment_result_path(customer_id: helpers.params[:customer_id], payment_id: payment.out_trade_no)
      )
    end
  end
end
