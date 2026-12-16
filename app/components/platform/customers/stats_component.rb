# frozen_string_literal: true

module Platform
  module Customers
    # Headline usage numbers for a platform customer: users, enabled modules,
    # stored records, and the most recent sign-in by anyone in the tenant.
    class StatsComponent < ApplicationComponent
      include Formatting

      def initialize(overview:)
        @overview = overview
      end

      def stats
        [
          { label: t("common.labels.users"), value: count(@overview.user_count), hint: users_breakdown },
          { label: t("common.labels.modules"), value: count(@overview.enabled_modules.size) },
          { label: t("maint_platform.customers.show.stats.records"), value: count(@overview.record_count) },
          { label: t("maint_platform.customers.show.stats.last_active"), value: last_active, hint: last_active_exact }
        ]
      end

      private

      def count(value) = helpers.number_with_delimiter(value)

      def users_breakdown
        t("maint_platform.customers.show.stats.users_breakdown",
          admins: t("maint_platform.customers.show.stats.admins", count: @overview.admin_count),
          members: t("maint_platform.customers.show.stats.members", count: @overview.member_count))
      end

      def last_active
        return t("maint_platform.customers.show.never") if @overview.last_sign_in_at.blank?

        relative_time_text(@overview.last_sign_in_at)
      end

      def last_active_exact
        helpers.format_datetime(@overview.last_sign_in_at) if @overview.last_sign_in_at.present?
      end
    end
  end
end
