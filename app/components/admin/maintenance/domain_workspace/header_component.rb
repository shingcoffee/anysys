# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Domain header card: identity tile, title, description, stats, domain
      # edit/delete, the current tab's create actions, and a resource tab strip
      # that keeps the selected domain across Entities, Pages, Flowcharts and
      # Journeys.
      class HeaderComponent < ApplicationComponent
        TABS = %i[entities pages flowcharts journeys].freeze
        DOMAIN_ICON = EntitiesContributor::ICONS[:domain]
        UNGROUPED_ICON = EntitiesContributor::ICONS[:ungrouped]
        WARNING_TILE = "bg-warning-subtle text-warning ring-1 ring-warning/20"
        IDENTITY_BUTTON = "inline-flex size-8 shrink-0 items-center justify-center rounded-md text-text-secondary transition-base hover:bg-surface-active hover:text-text-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent"

        renders_one :actions

        attr_reader :customer_id, :domain, :domain_key, :title, :description, :stats,
                    :tile_class, :icon_path, :current_tab, :counts

        def initialize(customer_id:, domain_key:, title:, description:, current_tab:, stats: [],
                       tile_class: nil, icon_path: nil, ungrouped: false, description_muted: false,
                       domain: nil, counts: nil)
          @customer_id = customer_id
          @domain = domain
          @domain_key = domain_key
          @title = title
          @description = description
          @stats = Array(stats)
          @tile_class = tile_class
          @icon_path = icon_path
          @current_tab = current_tab.to_sym
          @ungrouped = ungrouped
          @description_muted = description_muted
          @counts = counts
        end

        def ungrouped? = @ungrouped
        def description_muted? = @description_muted
        def domain_actions? = domain.present?
        def resolved_tile_class = ungrouped? ? WARNING_TILE : tile_class
        def resolved_icon_path = icon_path || (ungrouped? ? UNGROUPED_ICON : DOMAIN_ICON)

        def edit_domain_path
          helpers.edit_admin_maintenance_entity_domain_path(customer_id, domain)
        end

        def edit_domain_label = t("maint_core.entity_domains.index.edit_domain")

        def tabs
          TABS.filter_map do |tab|
            next if tab == :flowcharts && !flowchart_tab?
            next if tab == :journeys && !journey_tab?

            {
              key: tab,
              label: t("maint_core.nav.#{tab}"),
              path: tab_path(tab),
              active: tab == current_tab,
              count: count_for(tab)
            }
          end
        end

        private

        def count_for(tab)
          counts ? counts.public_send(tab) : 0
        end

        def flowchart_tab? = FlowchartVisibility.allowed?(helpers.current_user)
        def journey_tab? = JourneyVisibility.allowed?(helpers.current_user)

        def tab_path(tab)
          helpers.public_send(:"admin_maintenance_#{tab}_path", customer_id, domain_id: domain_key)
        end
      end
    end
  end
end
