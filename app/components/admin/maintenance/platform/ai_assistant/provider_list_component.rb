# frozen_string_literal: true

module Admin
  module Maintenance
    module Platform
      module AiAssistant
        # Every registered provider with its status and the jobs it holds. A
        # sidebar from `lg` up; below that a native <details> disclosure
        # showing the selected provider, so the panel stays near the top.
        class ProviderListComponent < ApplicationComponent
          STATUS_DOTS = {
            connected: "bg-success",
            attention: "bg-danger",
            untested: "bg-warning",
            not_set_up: "bg-border-strong"
          }.freeze

          def initialize(entries:, selected_key:, path_for:)
            @entries = entries
            @selected_key = selected_key.to_s
            @path_for = path_for
          end

          attr_reader :entries

          def selected_entry = entries.find { |entry| current?(entry) }

          def current?(entry) = entry.key == @selected_key

          def path(entry) = @path_for.call(entry.key)

          def dot_class(entry) = STATUS_DOTS.fetch(entry.status)

          def item_classes(entry)
            base = "flex items-start gap-3 rounded-md px-3 py-2 transition-colors"
            current?(entry) ? "#{base} bg-accent-subtle" : "#{base} hover:bg-surface-hover"
          end

          def name_classes(entry)
            base = "truncate text-body-sm font-medium"
            current?(entry) ? "#{base} text-accent-text" : "#{base} text-text-primary"
          end

          def job_tag(job) = I18n.t("ai_assistant.platform_settings.jobs.#{job}_tag")
        end
      end
    end
  end
end
