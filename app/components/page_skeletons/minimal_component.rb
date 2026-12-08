# frozen_string_literal: true

module PageSkeletons
  class MinimalComponent < BaseComponent
    def column_classes
      if member_shell?
        "relative mx-auto w-full min-w-0 max-w-lg"
      else
        "relative mx-auto w-full min-w-0 max-w-md px-4 pb-16 pt-10 sm:px-6 sm:pt-16"
      end
    end

    def surface_classes
      skin.minimal_surface_classes(shell)
    end
  end
end
