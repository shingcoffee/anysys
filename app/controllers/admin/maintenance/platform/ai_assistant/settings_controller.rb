# frozen_string_literal: true

module Admin
module Maintenance
module Platform
  module AiAssistant
    # Platform-owner settings for the AI Assistant: which provider holds each
    # platform job, and every provider's credentials and models. One page with
    # two always-editable forms (`section=jobs` / `section=vendor`); a failed
    # save re-renders it with the errors on the form that failed. Path-based
    # platform-owner gating happens via RouteAuthorization for any
    # controller_path starting with admin/maintenance/platform/.
    class SettingsController < ApplicationController
      dashboard_menu_item :maintenance

      before_action :set_provider_key
      before_action :load_providers
      before_action :set_feature_module

      def show; end

      def update
        result = ::AiAssistant::Activities::UpdateProviderSettings.call(
          provider: @provider_key, params: settings_params
        )
        if result.success?
          redirect_to settings_path(@provider_key),
                      notice: I18n.t("ai_assistant.platform_settings.flash.updated")
        else
          @errors = result.errors
          @failed_section = params[:section].to_s == "jobs" ? :jobs : :vendor
          @panel_settings = result.model if @failed_section == :vendor
          @submitted_assignees = submitted_assignees if @failed_section == :jobs
          render :show, status: :unprocessable_entity
        end
      end

      def test_connection
        result = ::AiAssistant::Activities::TestConnection.call(settings: @rows.fetch(@provider_key))
        if result.ok?
          redirect_to settings_path(@provider_key), notice: I18n.t("ai_assistant.platform_settings.test.ok")
        else
          redirect_to settings_path(@provider_key), alert: test_failure_message(result)
        end
      end

      private

      def test_failure_message(result)
        summary = I18n.t("ai_assistant.platform_settings.test.#{result.status}")
        return summary if result.message.blank?

        I18n.t("ai_assistant.platform_settings.test.failed_detail", summary: summary, message: result.message)
      end

      def set_provider_key
        keys = ::AiAssistant::Providers.keys.map(&:to_s)
        requested = params[:provider].to_s
        @provider_key =
          if keys.include?(requested)
            requested
          else
            ::AiAssistant::ProviderSettings.active_for(:generation)&.provider ||
              ::AiAssistant::ProviderSettings.active_for(:transcribe)&.provider ||
              ::AiAssistant::Providers.default_key.to_s
          end
      end

      def load_providers
        @providers = ::AiAssistant::Providers.keys.map { |key| ::AiAssistant::Providers.for(key) }
        @rows = ::AiAssistant::ProviderSettings.where(provider: @providers.map { |pc| pc.key.to_s }).index_by(&:provider)
        @rows[@provider_key] ||= ::AiAssistant::ProviderSettings.for_provider(@provider_key)
      end

      def set_feature_module
        @feature_module = FeatureModules::Module.find_by(key: "ai_assistant")
      end

      def settings_path(provider_key)
        base = "/#{current_customer.id}/admin/maintenance/platform/module_settings/ai_assistant/settings"
        "#{base}?provider=#{provider_key}"
      end

      def settings_params
        provider_class = ::AiAssistant::Providers.for(@provider_key)
        config_keys = provider_class.config_fields.map { |f| f[:name].to_sym }
        params.require(:ai_assistant_provider_settings)
              .permit(:api_key, :transcribe_assignee, :generation_assignee, *config_keys)
      end

      def submitted_assignees
        settings_params.to_h.slice("transcribe_assignee", "generation_assignee").symbolize_keys
      end
    end
  end
end
end
end
