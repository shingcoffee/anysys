# frozen_string_literal: true

module Support
  class ZammadSettingsComponent < ApplicationComponent
    def initialize(settings:)
      @settings = settings
    end

    attr_reader :settings

    def configured? = settings.configured?

    def status_badge
      if configured?
        { variant: :success, label: I18n.t("common.status.configured") }
      else
        { variant: :warning, label: I18n.t("support.ui.settings.not_configured") }
      end
    end

    def base_url_display
      settings.base_url.presence || I18n.t("common.labels.em_dash")
    end

    def token_present_label
      if settings.api_token_present?
        I18n.t("support.ui.settings.token_present")
      else
        I18n.t("support.ui.settings.token_absent")
      end
    end

    def webhook_installed_label
      if settings.webhook_installed?
        I18n.t("support.ui.settings.webhook_installed_yes")
      else
        I18n.t("support.ui.settings.webhook_installed_no")
      end
    end

    def webhook_url_display
      settings.webhook_url.presence || I18n.t("common.labels.em_dash")
    end

    def test_connection_path
      helpers.test_connection_admin_maintenance_platform_support_desk_path(customer_id)
    end

    def install_webhook_path
      helpers.install_webhook_admin_maintenance_platform_support_desk_path(customer_id)
    end

    def edit_path
      helpers.edit_admin_maintenance_platform_support_desk_path(customer_id)
    end

    private

    def customer_id
      helpers.params[:customer_id]
    end
  end
end
