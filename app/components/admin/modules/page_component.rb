# frozen_string_literal: true

module Admin
  module Modules
    # Shared header chrome for feature-module record pages.
    # Fills AdminPageComponent's identity tile from the feature-module key
    # unless the page passes its own `icon_path` / `icon_class` (a record page).
    class PageComponent < ApplicationComponent
      include Admin::Maintenance::Platform::ModuleSettingsHelper

      def initialize(module_key: nil, breadcrumbs:, title: nil, description: nil,
                     actions: [], width: nil, badges: [], wrap_title: false, wrap_actions: false,
                     icon_path: nil, icon_class: nil)
        @module_key = module_key.to_s.presence
        @icon_path = icon_path
        @icon_class = icon_class
        @breadcrumbs = breadcrumbs
        @title = title
        @description = description
        @actions = Array(actions)
        @width = width
        @badges = Array(badges)
        @wrap_title = wrap_title
        @wrap_actions = wrap_actions
      end

      def page_kwargs
        {
          breadcrumbs: tab_linked_breadcrumbs,
          title: @title,
          description: @description,
          actions: @actions,
          width: @width,
          badges: @badges,
          wrap_title: @wrap_title,
          wrap_actions: @wrap_actions,
          icon_path: icon_path,
          icon_class: icon_class
        }
      end

      private

      # Lead with the top-menu tab that fronts this module (e.g. Users, Email),
      # linked to its landing page so customers can walk back without the sidebar.
      # A page whose first crumb already names the tab only gains the link.
      def tab_linked_breadcrumbs
        crumbs = Array(@breadcrumbs).map { |crumb| crumb.respond_to?(:dup) ? crumb.dup : crumb }
        tab = @module_key && MenuRegistry.item_for_module(@module_key)
        customer = tab_customer
        return crumbs if crumbs.empty? || tab.nil? || customer.nil?

        tab_path = tab.path_for(customer)
        first = crumbs.first
        if first && (first[:label] || first["label"]) == tab.label
          first[:path] ||= tab_path if crumbs.size > 1
          return crumbs
        end

        [{ label: tab.label, path: tab_path }, *crumbs]
      end

      def tab_customer
        if helpers.respond_to?(:current_customer) && helpers.current_customer.present?
          helpers.current_customer
        elsif helpers.params[:customer_id].present?
          Customer.new(id: helpers.params[:customer_id])
        end
      end

      def icon_path
        return @icon_path if @icon_path.present?
        return Admin::Maintenance::Platform::ModuleSettingsHelper::DEFAULT_MODULE_ICON_PATH if @module_key.blank?

        module_header_icon_path(@module_key)
      end

      def icon_class
        return @icon_class if @icon_path.present? && @icon_class.present?
        return "bg-surface-active text-text-secondary" if @module_key.blank?

        module_color_classes(@module_key)
      end
    end
  end
end
