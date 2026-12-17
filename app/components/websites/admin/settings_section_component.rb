# frozen_string_literal: true

module Websites
  module Admin
    # One settings row. Inline (default) is a two-column list; stacked puts
    # the heading above the content. Not a card — the parent supplies chrome.
    class SettingsSectionComponent < ApplicationComponent
      renders_one :aside

      def initialize(id:, heading:, description: nil, stacked: false, data: {}, description_id: nil)
        @id = id
        @heading = heading
        @description = description
        @stacked = stacked
        @data = data
        @description_id = description_id
      end

      attr_reader :id, :heading, :description, :description_id

      def heading_id
        "#{id}-heading"
      end

      def stacked?
        @stacked
      end

      def section_data
        @data
      end
    end
  end
end
