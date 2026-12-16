# frozen_string_literal: true

module Platform
  module Customers
    # Shared value formatting for the platform customer page components.
    module Formatting
      def blank_value(key = "maint_platform.customers.show.not_set")
        tag.span(t(key), class: "text-text-muted")
      end

      def formatted_time(value)
        return blank_value if value.blank?

        tag.time(helpers.format_datetime(value), datetime: value.iso8601)
      end

      # "5 minutes ago", with the exact timestamp on hover.
      def relative_time(value, blank_key: "maint_platform.customers.show.never")
        return blank_value(blank_key) if value.blank?

        tag.time(relative_time_text(value), datetime: value.iso8601, title: helpers.format_datetime(value))
      end

      def relative_time_text(value)
        key = value.to_time > Time.current ? "chrome.admin_table.time_in" : "chrome.admin_table.time_ago"
        t(key, time: helpers.time_ago_in_words(value))
      end

      def initial_for(text)
        text.to_s.strip.first.to_s.upcase.presence || "?"
      end
    end
  end
end
