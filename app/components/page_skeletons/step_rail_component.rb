# frozen_string_literal: true

module PageSkeletons
  # Journey rail for the stepper skeleton. Reuses Journeys::ProgressComponent
  # label/state logic (done / current / upcoming) and paints the approved
  # vertical desktop + horizontal mobile markers.
  class StepRailComponent < ::Journeys::ProgressComponent
    def initialize(journey:, journey_step: nil, palette: nil)
      super(journey: journey, current_key: key_for(journey_step))
      @palette = palette
    end

    attr_reader :palette

    def marker_classes(index)
      case state(index)
      when :done
        "bg-slate-900 text-white"
      when :current
        palette ? "#{palette.current_marker} #{palette.current_ring}" : "bg-indigo-600 text-white shadow-sm shadow-indigo-600/30 ring-4 ring-indigo-50"
      else
        "bg-white text-xs font-semibold text-slate-400 ring-1 ring-slate-200"
      end
    end

    def connector_classes(index)
      if index < current_index
        palette ? palette.connector : "bg-indigo-500"
      else
        "bg-slate-200"
      end
    end

    def current_badge_classes
      palette&.current_badge.presence || "bg-indigo-50 text-indigo-700"
    end

    def description_for(step)
      return if step.respond_to?(:label) && step.label.blank? && !step.respond_to?(:description)

      step.respond_to?(:description) ? step.description.to_s.presence : nil
    end

    private

    def key_for(step)
      return if step.nil?
      return step if step.is_a?(String) || step.is_a?(Symbol)

      step.respond_to?(:key) ? step.key : step.to_s
    end
  end
end
