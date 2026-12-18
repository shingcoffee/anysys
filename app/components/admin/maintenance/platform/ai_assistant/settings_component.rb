# frozen_string_literal: true

module Admin
  module Maintenance
    module Platform
      module AiAssistant
        # Platform-owner AI Assistant settings: the job-assignment form on
        # top, then the provider list beside the selected provider's panel.
        # Both forms are always editable; +failed_section+ (:jobs / :vendor)
        # says which one the +errors+ of a failed save belong to.
        class SettingsComponent < ApplicationComponent
          def initialize(customer_id:, providers:, rows:, selected_key:, panel_settings: nil,
                         errors: [], failed_section: nil, submitted_assignees: {})
            @customer_id         = customer_id
            @entries             = ProviderEntry.build_all(providers, rows)
            @selected_key        = selected_key.to_s
            @panel_settings      = panel_settings
            @errors              = Array(errors)
            @failed_section      = failed_section&.to_sym
            @submitted_assignees = submitted_assignees.to_h.symbolize_keys
          end

          attr_reader :entries, :submitted_assignees

          def selected_entry
            @selected_entry ||= entries.find { |entry| entry.key == @selected_key } || entries.first
          end

          def panel_settings
            @panel_settings || selected_entry.settings || ::AiAssistant::ProviderSettings.new(provider: selected_entry.key)
          end

          def errors_for(section) = @failed_section == section ? @errors : []

          def base_path
            "/#{@customer_id}/admin/maintenance/platform/module_settings/ai_assistant/settings"
          end

          def settings_path(provider_key = selected_entry.key) = "#{base_path}?provider=#{provider_key}"

          def test_connection_path = "#{base_path}/test_connection?provider=#{selected_entry.key}"
        end
      end
    end
  end
end
