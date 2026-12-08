# frozen_string_literal: true

module PageSkeletons
  class CanvasComponent < BaseComponent
    def show_meta?
      Array(layout.profile&.fields).any? { |field| field_label_for(field).present? }
    end

    def card_classes
      skin.canvas_card_classes(shell)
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
