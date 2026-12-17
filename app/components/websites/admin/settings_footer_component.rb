# frozen_string_literal: true

module Websites
  module Admin
    # Footer tab: blurb plus reorderable link columns. Field names stay nested
    # under website[footer] so Save posts them with the rest of the site.
    class SettingsFooterComponent < ApplicationComponent
      def initialize(form:)
        @form = form
      end

      attr_reader :form

      delegate :footer_hash, :footer_columns, :links_for, :field_error, :add_column_slot?,
               to: :form
    end
  end
end
