# frozen_string_literal: true

module Admin
  module Maintenance
    module Platform
      module AiAssistant
        # One registered vendor as the settings page shows it: the stored row
        # (nil until the vendor is first opened), the platform jobs it holds,
        # and one status derived from readiness plus the last Test connection.
        class ProviderEntry
          JOBS = %i[transcribe generation].freeze
          MODEL_FIELDS = { transcribe: "model", generation: "chat_model" }.freeze
          STATUS_VARIANTS = { connected: :success, attention: :danger, untested: :warning, not_set_up: :default }.freeze

          def self.build_all(provider_classes, rows)
            provider_classes.map do |provider_class|
              row = rows[provider_class.key.to_s]
              new(provider_class: provider_class, settings: row,
                  jobs: JOBS.select { |job| row&.public_send(:"#{job}_active?") })
            end
          end

          attr_reader :provider_class, :settings, :jobs

          def initialize(provider_class:, settings:, jobs: [])
            @provider_class = provider_class
            @settings = settings
            @jobs = jobs
          end

          def key  = provider_class.key.to_s
          def name = provider_class.display_name

          def configured? = settings.present? && settings.configured?

          # A failed check recorded before the vendor had credentials says
          # nothing about them, so an unconfigured vendor is only "not set up".
          def status
            return :not_set_up unless configured?

            case settings.last_health_check_status
            when "ok"                                 then :connected
            when "configuration_error", "unreachable" then :attention
            else                                           :untested
            end
          end

          def status_label   = I18n.t("ai_assistant.platform_settings.provider_status.#{status}")
          def status_variant = STATUS_VARIANTS.fetch(status)

          def supported_jobs = JOBS.select { |job| supports?(job) }
          def supports?(job) = provider_class.public_send(:"supports_#{job}?")

          def last_checked_at = configured? ? settings.last_health_check_at : nil
          def health_message  = status == :attention ? settings.last_health_check_message.presence : nil

          # The models the vendor listed at its last Test connection.
          def listed_models
            Array(settings&.config_value(:generation_models)).filter_map do |item|
              next unless item.is_a?(Hash)

              id = (item["id"] || item[:id]).to_s
              { id: id, display_name: (item["display_name"] || item[:display_name] || id).to_s } if id.present?
            end
          end

          # The model this vendor uses for +job+, as { label:, value: }; nil
          # when the vendor has no model setting for that job.
          def model_summary(job)
            field = model_field(job)
            return unless field

            value = settings&.config_value(field[:name]).presence || field[:default]
            { label: provider_class.field_label(field), value: model_display(value) }
          end

          private

          def model_field(job)
            Array(provider_class.config_fields).find { |field| field[:name].to_s == MODEL_FIELDS.fetch(job) }
          end

          def model_display(value)
            return I18n.t("ai_assistant.platform_settings.jobs.provider_default") if value.blank?

            listed_models.find { |model| model[:id] == value.to_s }&.fetch(:display_name) || value.to_s
          end
        end
      end
    end
  end
end
