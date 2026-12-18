# frozen_string_literal: true

module Admin
  module Maintenance
    module Platform
      module AiAssistant
        # The "Platform jobs" form: one provider select per job. A provider
        # that is not set up is listed but disabled (unless it already holds
        # the job), so a save can only pick a provider that can do the work.
        class JobAssignmentsComponent < ApplicationComponent
          PARAM_KEY = "ai_assistant_provider_settings"

          def initialize(entries:, form_path:, errors: [], submitted: {})
            @entries   = entries
            @form_path = form_path
            @errors    = Array(errors)
            @submitted = submitted.to_h.symbolize_keys
          end

          attr_reader :form_path, :errors

          def jobs
            ProviderEntry::JOBS.map { |job| job_view(job) }
          end

          def errors_message = errors.join(" · ")

          def heading_id = "ai-assistant-jobs-heading"

          private

          def job_view(job)
            holder = @entries.find { |entry| entry.jobs.include?(job) }
            param = :"#{job}_assignee"
            selected = @submitted.key?(param) ? @submitted[param].to_s : holder&.key.to_s
            {
              key: job,
              input_id: "#{PARAM_KEY}_#{param}",
              input_name: "#{PARAM_KEY}[#{param}]",
              title: I18n.t("ai_assistant.platform_settings.jobs.#{job}"),
              hint: I18n.t("ai_assistant.platform_settings.jobs.#{job}_hint"),
              selected: selected,
              options: options_for(job, selected),
              model: holder&.model_summary(job)
            }
          end

          def options_for(job, selected)
            @entries.select { |entry| entry.supports?(job) }.map do |entry|
              ready = entry.configured? || entry.key == selected
              label = ready ? entry.name : I18n.t("ai_assistant.platform_settings.jobs.option_not_set_up", name: entry.name)
              { value: entry.key, label: label, disabled: !ready }
            end
          end
        end
      end
    end
  end
end
