# frozen_string_literal: true

module PageSkeletons
  class SidebarComponent < BaseComponent
    def show_aside?
      highlights.any? || show_summary? || note.present?
    end

    def show_summary?
      Array(layout.profile&.fields).any? { |field| field_label_for(field).present? }
    end

    def form_column_classes
      show_aside? ? "min-w-0 lg:col-span-8" : "min-w-0"
    end

    def grid_classes
      show_aside? ? "grid min-w-0 items-start gap-6 lg:grid-cols-12 lg:gap-8" : "min-w-0"
    end

    private

    def field_label_for(field)
      label =
        if field.respond_to?(:label)
          field.label
        elsif field.is_a?(Hash)
          field[:label] || field["label"]
        end
      label.to_s.squish.presence
    end
  end
end
