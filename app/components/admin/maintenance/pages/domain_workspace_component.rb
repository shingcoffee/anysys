# frozen_string_literal: true

module Admin
  module Maintenance
    module Pages
      # Pages index for the platform owner, one domain at a time: the domain
      # rail, then that domain's pages grouped by entity.
      class DomainWorkspaceComponent < ApplicationComponent
        include Admin::Maintenance::DomainWorkspace::Selection
        include Admin::Maintenance::DomainWorkspace::StatusScoped

        FRAME_ID = "page-domains"
        AUDIENCES = [
          [:audience_admin, "common.visibility.admin"],
          [:audience_member, "common.visibility.member"],
          [:audience_public, "common.visibility.public"]
        ].freeze

        attr_reader :customer_id

        def initialize(sections:, customer_id:, selected: nil, query: nil, status: nil, tab_counts: {})
          @sections = Array(sections)
          @customer_id = customer_id
          @selected = selected.to_s.presence
          @tab_counts = tab_counts || {}
          assign_query_and_status(query: query, status: status)
        end

        def frame_id = FRAME_ID
        def workspace = "pages"
        def index_path_helper = :admin_maintenance_pages_path
        def count_i18n_key = "maint_core.domain_workspace.stats.page_count"
        def ungrouped_hint_key = "maint_core.domain_workspace.pages.not_in_domain_hint"
        def item_record(item) = item.page

        def page_groups
          grouped = filtered_items.group_by { |item| item.page.entity }
          EntityDomains::EntityOrder.sort(grouped.keys.compact).map { |entity| [entity, grouped[entity]] }.tap do |list|
            list << [nil, grouped[nil]] if grouped.key?(nil)
          end
        end

        def new_page_path = helpers.new_admin_maintenance_page_path(customer_id)
        def page_path(page) = helpers.admin_maintenance_page_path(customer_id, page)
        def edit_page_path(page) = helpers.edit_admin_maintenance_page_path(customer_id, page)
        def preview_path(page) = helpers.admin_maintenance_page_preview_path(customer_id, page)
        def entity_path(entity) = helpers.admin_maintenance_entity_path(customer_id, entity)
        def processing_path(processing) = helpers.admin_maintenance_flowchart_path(customer_id, processing.id)

        def audience_labels(page)
          AUDIENCES.filter_map { |flag, key| t(key) if page.public_send(flag) }
        end

        def page_menu(page)
          items = [
            { label: t("maint_core.nav.versions"), path: "#",
              data: { turbo: "false", action: "versions#open", "versions-id-param": page.id,
                      "versions-name-param": page.name } }
          ]
          if helpers.can_copy_definition?(page)
            items << { label: t("common.actions.copy"), path: helpers.admin_maintenance_page_copy_path(customer_id, page) }
          end
          items << { label: t("maint_core.pages.preview"), path: preview_path(page), data: { turbo_frame: "_top" } }
          if helpers.can_destroy_definition?(page)
            items << :separator
            items << { label: t("common.actions.delete"), path: page_path(page), method: :delete, tone: :danger,
                       data: { turbo_confirm: t("maint_core.pages.index.delete_confirm", name: page.name) } }
          end
          items
        end
      end
    end
  end
end
