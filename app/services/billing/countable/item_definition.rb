# frozen_string_literal: true

module Billing
  module Countable
    # A "monthly" item counts what happened in the current calendar month; its
    # counter receives the month range. A "total" item counts what exists now.
    ItemDefinition = Struct.new(:key, :category, :period, :counter, keyword_init: true) do
      def count_for(customer, at: Time.current)
        period == "monthly" ? counter.call(customer, at.all_month) : counter.call(customer)
      end

      def default_period = period
      def default_label = I18n.t("comp_billing.countable_items.#{key}.label")
      def default_description = I18n.t("comp_billing.countable_items.#{key}.description")
      def default_unit = I18n.t("comp_billing.countable_items.#{key}.unit")
      def default_category = I18n.t("comp_billing.countable_items_form.category.#{category}")
    end
  end
end
