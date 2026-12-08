# frozen_string_literal: true

module PageSkeletons
  class FlashBannerComponent < ApplicationComponent
    def initialize(notice: nil, alert: nil)
      @notice = notice
      @alert = alert
    end

    attr_reader :notice, :alert

    def render?
      notice.present? || alert.present?
    end
  end
end
