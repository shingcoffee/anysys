# frozen_string_literal: true

module PageSkeletons
  # Heading above a split skeleton's form card, worded by the page's purpose.
  class FormHeaderComponent < ApplicationComponent
    PURPOSES = %w[sign_up create update continue].freeze

    def initialize(purpose:)
      @purpose = purpose.to_s
    end

    def render?
      PURPOSES.include?(@purpose)
    end

    def call
      tag.div(class: "mb-6 border-b border-slate-100 pb-5") do
        tag.h2(t("comp_page_skeletons.form.heading.#{@purpose}"),
               class: "min-w-0 break-words text-lg font-semibold tracking-tight text-slate-900")
      end
    end
  end
end
