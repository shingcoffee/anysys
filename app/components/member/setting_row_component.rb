# frozen_string_literal: true

module Member
  # One row of a settings list card: icon well, title with an optional
  # status badge, description, and the row's action (the block content) on
  # the right. Stack rows inside a flush Member::PageSectionComponent.
  class SettingRowComponent < ApplicationComponent
    include UsesSiteChrome

    ICON_PATHS = {
      key:          "M15.75 5.25a3 3 0 013 3m3 0a6 6 0 01-7.03 5.91c-.57-.1-1.17.03-1.58.44L10.5 17.25H8.25v2.25H6v2.25H2.25v-2.82c0-.6.24-1.17.66-1.59l6.4-6.41c.41-.41.54-1.01.44-1.58A6 6 0 1121.75 8.25z",
      shield:       "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6l8-3z",
      shield_check: "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6l8-3zM9 12l2 2 4-4",
      clock:        "M12 6v6l4 2m5-2a9 9 0 11-18 0 9 9 0 0118 0z",
      user:         "M16 14a4 4 0 10-8 0M12 11a3 3 0 100-6 3 3 0 000 6zM4 21a8 8 0 0116 0",
      sign_out:     "M15.75 9V5.25A2.25 2.25 0 0013.5 3h-6a2.25 2.25 0 00-2.25 2.25v13.5A2.25 2.25 0 007.5 21h6a2.25 2.25 0 002.25-2.25V15m3 0l3-3m0 0l-3-3m3 3H9"
    }.freeze

    def initialize(title:, icon:, description: nil, tone: :neutral, badge: nil)
      @title       = title
      @icon        = icon
      @description = description
      @tone        = tone
      @badge       = badge
    end

    attr_reader :title, :icon, :description, :badge

    def icon_path = ICON_PATHS.fetch(icon)

    def well_class
      tone =
        case @tone
        when :success then chrome.success_well_class
        when :warning then chrome.warning_well_class
        else chrome.neutral_well_class
        end
      "#{chrome.well_shape_class} size-10 #{tone}"
    end
  end
end
