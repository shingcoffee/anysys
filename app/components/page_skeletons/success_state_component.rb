# frozen_string_literal: true

module PageSkeletons
  class SuccessStateComponent < ApplicationComponent
    def initialize(message:, restart_url: nil, palette: nil)
      @message = message
      @restart_url = restart_url
      @palette = palette
    end

    attr_reader :message, :restart_url, :palette

    def restart?
      restart_url.present?
    end
  end
end
