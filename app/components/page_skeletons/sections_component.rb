# frozen_string_literal: true

module PageSkeletons
  class SectionsComponent < BaseComponent
    def form_column_classes
      show_section_index? ? "min-w-0 lg:col-span-9" : "min-w-0"
    end

    def grid_classes
      show_section_index? ? "grid min-w-0 items-start gap-6 lg:grid-cols-12 lg:gap-8" : "min-w-0"
    end
  end
end
