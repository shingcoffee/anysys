# frozen_string_literal: true

module Admin
module Maintenance
module Platform
  # Platform-owner Zammad connection settings. Path-based platform-owner gating
  # happens via RouteAuthorization for any controller_path starting with
  # admin/maintenance/platform/.
  class SupportDesksController < ApplicationController
    dashboard_menu_item :maintenance

    def show
      @settings = ::Support::ZammadSettings.instance
    end

    def edit
      @settings = ::Support::ZammadSettings.instance
      @errors = {}
    end

    def update
      result = ::Support::Activities::UpdateSettings.call(params: settings_params)
      return redirect_to(desk_path, notice: t("support.flash.settings_updated")) if result.success?

      @settings = result.model
      @errors = result.errors
      render :edit, status: :unprocessable_entity
    end

    def test_connection
      redirect_with ::Support::Activities::TestConnection.call,
                    notice: "support.flash.connection_ok", alert: "support.errors.connection_failed"
    end

    def install_webhook
      redirect_with ::Support::Activities::InstallWebhook.call,
                    notice: "support.flash.webhook_installed", alert: "support.errors.webhook_install_failed"
    end

    private

    def desk_path
      admin_maintenance_platform_support_desk_path(current_customer_id)
    end

    def redirect_with(result, notice:, alert:)
      message = result.success? ? { notice: t(notice) } : { alert: t(alert, message: result.messages.to_sentence) }
      redirect_to desk_path, message
    end

    def settings_params
      params.require(:support_zammad_settings).permit(:base_url, :callback_base_url, :group_name, :api_token)
    end
  end
end
end
end
