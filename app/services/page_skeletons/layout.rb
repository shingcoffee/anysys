# frozen_string_literal: true

module PageSkeletons
  Layout = Data.define(:key, :presentation, :profile, :eyebrow, :title, :subtitle, :intro,
                       :form_width, :purpose, :journey_rail, :style, :theme) do
    def initialize(key:, presentation:, profile:, eyebrow:, title:, subtitle:, intro:,
                   form_width:, purpose:, journey_rail:, style: nil, theme: nil)
      super
    end

    def submit_label_key = "page_skeletons.actions.#{purpose}"
    def claims_intro? = intro.any?
    def split? = key == "spotlight"
  end
end
