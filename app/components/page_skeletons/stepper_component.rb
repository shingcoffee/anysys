# frozen_string_literal: true

module PageSkeletons
  class StepperComponent < BaseComponent
    def show_rail?
      layout.journey_rail && journey.present?
    end
  end
end
