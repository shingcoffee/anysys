# frozen_string_literal: true

module PageSkeletons
  # Conservative checks: a preferred frame is used only when the form's
  # profile can sit in it without clipping or looking sparse-wrong.
  module FrameFit
    module_function

    def fits?(frame, profile, highlights: [], journey: nil, purpose: nil, update_only: false)
      case frame.to_s
      when "minimal"
        profile.inputs <= 3 && profile.weight <= 4 && profile.tall_inputs == 0 && Array(highlights).empty?
      when "cover"
        profile.inputs <= 4 && profile.tall_inputs == 0 && profile.max_row_columns <= 2
      when "spotlight"
        profile.weight <= 9 && profile.max_row_columns <= 2 && profile.tall_inputs <= 1
      when "hero"
        profile.weight <= 18 && profile.max_row_columns <= 2
      when "sidebar"
        profile.max_row_columns <= 2
      when "sections"
        profile.sections.size >= 2
      when "canvas", "classic"
        true
      when "stepper"
        journey.present?
      when "editorial"
        !profile.has_inputs && !update_only
      when "document"
        update_only
      else
        false
      end
    end
  end
end
