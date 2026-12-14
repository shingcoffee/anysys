# frozen_string_literal: true

module Billing
  module Admin
    # Settings page frame for tenant billing. Adds the Billing breadcrumb;
    # section navigation lives in the settings sidebar, not in-page tabs.
    class CustomerBillingPageComponent < ApplicationComponent
      attr_reader :customer_id, :title, :description, :actions, :printable

      def initialize(customer_id:, title:, description: nil, breadcrumbs: [], actions: [], printable: false)
        @customer_id = customer_id
        @title = title
        @description = description
        @breadcrumbs = Array(breadcrumbs)
        @actions = Array(actions)
        @printable = printable
      end

      def page_breadcrumbs
        [
          { label: I18n.t("settings_navigation.groups.billing"),
            path: helpers.admin_settings_billing_subscription_path(customer_id) },
          *@breadcrumbs
        ]
      end
    end
  end
end
