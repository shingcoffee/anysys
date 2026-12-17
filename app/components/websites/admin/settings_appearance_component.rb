# frozen_string_literal: true

module Websites
  module Admin
    # Appearance tab: compact theme presets, optional fine-tune, live preview.
    class SettingsAppearanceComponent < ApplicationComponent
      def initialize(form:)
        @form = form
      end

      attr_reader :form

      delegate :website, :theme, :presets, :field_error, :preset_checked?, :customized?,
               :font_library_url,
               to: :form
    end
  end
end
