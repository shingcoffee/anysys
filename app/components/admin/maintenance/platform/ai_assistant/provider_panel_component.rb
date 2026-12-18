# frozen_string_literal: true

module Admin
  module Maintenance
    module Platform
      module AiAssistant
        # The selected provider: status and Test connection in the header
        # (read from the stored row), then its always-editable credentials and
        # configuration form. +settings+ is the row the form shows — the stored
        # row, or the submitted one when a save failed.
        class ProviderPanelComponent < ApplicationComponent
          PARAM_KEY = JobAssignmentsComponent::PARAM_KEY
          CREDENTIAL_FIELD = /\A(access_key_id|api_key|secret|token|password)/i
          MODEL_FIELD = "chat_model"

          def initialize(entry:, settings:, form_path:, test_connection_path:, errors: [])
            @entry = entry
            @settings = settings
            @form_path = form_path
            @test_connection_path = test_connection_path
            @errors = Array(errors)
          end

          attr_reader :entry, :settings, :form_path, :test_connection_path, :errors

          def errors_message = errors.join(" · ")

          def heading_id = "ai-assistant-provider-#{entry.key}-heading"

          def supports_text
            jobs = entry.supported_jobs.map { |job| t("ai_assistant.platform_settings.jobs.#{job}") }
            t("ai_assistant.platform_settings.supports", jobs: jobs.join(" · "))
          end

          def checked_text
            return unless entry.last_checked_at

            t("ai_assistant.platform_settings.status.checked_ago", time: time_ago_in_words(entry.last_checked_at))
          end

          def fieldsets
            [
              { key: :credentials, inputs: [api_key_input] + credential_fields.map { |field| config_input(field) } },
              { key: :configuration, inputs: option_fields.map { |field| config_input(field) } }
            ].reject { |fieldset| fieldset[:inputs].empty? }
          end

          def listed_models = entry.listed_models

          def model_suggestions_id = input_id("#{MODEL_FIELD}_suggestions")

          private

          def provider_class = entry.provider_class
          def config_fields  = Array(provider_class.config_fields)

          def credential_field?(field)
            field[:type] == :password || field[:name].to_s.match?(CREDENTIAL_FIELD)
          end

          def credential_fields = config_fields.select { |field| credential_field?(field) }
          def option_fields     = config_fields.reject { |field| credential_field?(field) }

          def api_key_input
            input(:api_key, provider_class.credential_label(:api_key), kind: :secret, stored: settings.api_key.present?)
          end

          def config_input(field)
            name = field[:name].to_s
            if field[:type] == :password
              input(name, provider_class.field_label(field), kind: :secret, stored: settings.config_value(name).present?)
            else
              input(name, provider_class.field_label(field), kind: name == MODEL_FIELD ? :model : :text,
                                                             value: settings.config_value(name).presence || field[:default])
            end
          end

          def input(name, label, kind:, value: nil, stored: false)
            { id: input_id(name), name: "#{PARAM_KEY}[#{name}]", label: label, kind: kind,
              value: value, stored: stored, hint: provider_class.field_hint(name) }
          end

          def input_id(name) = "#{PARAM_KEY}_#{name}"
        end
      end
    end
  end
end
