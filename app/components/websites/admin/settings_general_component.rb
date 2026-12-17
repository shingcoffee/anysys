# frozen_string_literal: true

module Websites
  module Admin
    # General tab: publishing, identity, search appearance, and page defaults.
    class SettingsGeneralComponent < ApplicationComponent
      def initialize(form:)
        @form = form
      end

      attr_reader :form

      delegate :website, :seo_hash, :field_error, :site_address, :published?, :layouts,
               :layout_groups, :selected_layout_key, :resolved_customer_id,
               to: :form
    end
  end
end
