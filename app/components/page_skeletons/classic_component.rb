# frozen_string_literal: true

module PageSkeletons
  class ClassicComponent < BaseComponent
    def header_icon
      highlights.first&.dig(:icon).presence || "sparkles"
    end
  end
end
