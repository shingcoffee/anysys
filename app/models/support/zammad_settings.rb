# frozen_string_literal: true

module Support
  # Platform-wide Zammad connection (one row). Secrets are encrypted.
  class ZammadSettings < ApplicationRecord
    self.table_name = "support_zammad_settings"

    encrypts :api_token
    encrypts :webhook_secret

    def self.instance
      first || create!
    end

    def configured?
      base_url.present? && api_token.present?
    end

    def webhook_installed?
      zammad_webhook_id.present? && zammad_trigger_id.present?
    end

    def webhook_url
      return if callback_base_url.blank?

      callback_base_url.chomp("/") + Rails.application.routes.url_helpers.support_zammad_webhook_path
    end

    def api_token_present?
      api_token.present?
    end
  end
end
