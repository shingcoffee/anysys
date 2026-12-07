# frozen_string_literal: true

module Admin
  module Maintenance
    # Tenant-path index pages for entities, pages, and flowcharts are grouped
    # by entity domain for the platform owner. Domains belong to a tenant and
    # are a platform-owner organizing tool, so Shared Resources and tenant
    # admins keep the flat table.
    module DomainGrouping
      def domain_grouping?
        !shared_resources_mode? && EntityDomainVisibility.allowed?(current_user)
      end
    end
  end
end
