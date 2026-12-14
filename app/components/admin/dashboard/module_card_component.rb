# frozen_string_literal: true

module Admin
  module Dashboard
    # One enabled-module card on Admin Home.
    class ModuleCardComponent < ApplicationComponent
      include Admin::Maintenance::Platform::ModuleSettingsHelper

      Link = Struct.new(:label, :href, keyword_init: true)

      attr_reader :key, :name, :description, :primary, :secondaries

      def initialize(key:, name:, description:, primary: nil, secondaries: [])
        @key = key
        @name = name
        @description = description
        @primary = primary
        @secondaries = Array(secondaries)
      end

      def module_icon_path
        Admin::Maintenance::Platform::ModuleSettingsHelper::MODULE_ICON_PATHS.fetch(
          key.to_s,
          Admin::Maintenance::Platform::ModuleSettingsHelper::DEFAULT_MODULE_ICON_PATH
        )
      end

      def icon_well_classes
        module_color_classes(key)
      end

      def show_footer?
        primary_link.present? || secondary_links.any?
      end

      def primary_link
        coerce_link(primary)
      end

      def secondary_links
        secondaries.filter_map { |link| coerce_link(link) }
      end

      private

      def coerce_link(link)
        return if link.nil?

        label = read_attr(link, :label)
        href = read_attr(link, :href)
        return if href.blank?

        Link.new(label: label, href: href)
      end

      def read_attr(obj, name)
        return if obj.nil?
        return obj[name] || obj[name.to_s] if obj.is_a?(Hash)

        obj.public_send(name) if obj.respond_to?(name)
      end
    end
  end
end
