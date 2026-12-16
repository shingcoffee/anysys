# frozen_string_literal: true

require "rqrcode"

module Payments
  # The PSP-issued code_url carries a short-lived authorization the shopper's
  # browser must trust — it must never be sent to a third-party image service,
  # so the QR is rendered as inline SVG server-side.
  module QrSvg
    OPTIONS = {
      offset: 0, color: "000", shape_rendering: "crispEdges", module_size: 5,
      standalone: true, use_path: true, viewbox: true
    }.freeze

    def self.render(code_url)
      return "" if code_url.to_s.empty?

      RQRCode::QRCode.new(code_url.to_s, level: :m).as_svg(**OPTIONS).html_safe
    end
  end
end
