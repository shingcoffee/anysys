# frozen_string_literal: true

module Admin
  module Maintenance
    module Flowcharts
      # Flowcharts index for the platform owner, one domain at a time. A
      # flowchart that serves several domains appears in each.
      class DomainWorkspaceComponent < ApplicationComponent
        include Admin::Maintenance::DomainWorkspace::Selection
        include Admin::Maintenance::DomainWorkspace::StatusScoped

        FRAME_ID = "flowchart-domains"
        USED_BY_LIMIT = 2

        attr_reader :customer_id

        def initialize(sections:, customer_id:, selected: nil, query: nil, status: nil, tab_counts: {})
          @sections = Array(sections)
          @customer_id = customer_id
          @selected = selected.to_s.presence
          @tab_counts = tab_counts || {}
          assign_query_and_status(query: query, status: status)
        end

        def frame_id = FRAME_ID
        def workspace = "flowcharts"
        def index_path_helper = :admin_maintenance_flowcharts_path
        def count_i18n_key = "maint_core.domain_workspace.stats.flowchart_count"
        def ungrouped_hint_key = "maint_core.domain_workspace.flowcharts.not_in_domain_hint"
        def item_record(item) = item.flowchart

        def new_flowchart_path = helpers.new_admin_maintenance_flowchart_path(customer_id)
        def flowchart_path(flowchart) = helpers.admin_maintenance_flowchart_path(customer_id, flowchart)
        def edit_flowchart_path(flowchart) = helpers.edit_admin_maintenance_flowchart_path(customer_id, flowchart)
        def page_path(page_id) = helpers.admin_maintenance_page_path(customer_id, page_id)

        def used_by_pages(item) = Array(item.pages)
        def used_by_visible(item) = used_by_pages(item).first(USED_BY_LIMIT)
        def used_by_rest(item) = [used_by_pages(item).size - USED_BY_LIMIT, 0].max
        def multi_domain?(item) = item.domain_count.to_i > 1
        def elements_count(flowchart) = Array(flowchart.elements).length

        def flowchart_menu(flowchart)
          items = [
            { label: t("maint_core.nav.versions"), path: "#",
              data: { turbo: "false", action: "versions#open", "versions-id-param": flowchart.id,
                      "versions-name-param": flowchart.name } }
          ]
          if helpers.can_copy_definition?(flowchart)
            items << { label: t("common.actions.copy"), path: helpers.admin_maintenance_flowchart_copy_path(customer_id, flowchart) }
          end
          if helpers.can_destroy_definition?(flowchart)
            items << :separator
            items << { label: t("common.actions.delete"), path: flowchart_path(flowchart), method: :delete, tone: :danger,
                       data: { turbo_confirm: t("maint_core.flowcharts.index.delete_confirm", name: flowchart.name) } }
          end
          items
        end
      end
    end
  end
end
