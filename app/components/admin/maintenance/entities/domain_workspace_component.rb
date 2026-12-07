# frozen_string_literal: true

module Admin
  module Maintenance
    module Entities
      # Entities index for the platform owner, one domain (sub-system) at a
      # time: a domain rail with entity counts, then the selected domain's
      # header and its entities. Shared entities the customer has not placed
      # get a trailing "Not in a domain" rail entry.
      class DomainWorkspaceComponent < ApplicationComponent
        include Admin::Maintenance::DomainWorkspace::Selection

        FRAME_ID = "entity-domains"
        KIND_FILTERS = [nil, *EntityDomains::Layout::KINDS].freeze
        attr_reader :customer_id, :query, :kind

        def initialize(sections:, customer_id:, selected: nil, query: nil, kind: nil, tab_counts: {})
          @sections = Array(sections)
          @customer_id = customer_id
          @selected = selected.to_s.presence
          @query = query.to_s.strip
          @kind = EntityDomains::Layout::KINDS.include?(kind.to_s) ? kind.to_s : nil
          @tab_counts = tab_counts || {}
        end

        def frame_id = FRAME_ID
        def workspace = "entities"

        def rail_meta(section)
          t("maint_core.entity_domains.index.entity_count", count: section.items.size)
        end

        def stats
          bridges = current.items.count { |item| item.entity.bridge_entity? }
          [
            t("maint_core.entity_domains.index.entity_count", count: current.items.size - bridges),
            t("maint_core.entity_domains.workspace.bridge_count", count: bridges)
          ]
        end

        def header_description
          if domain
            domain.description.presence || t("maint_core.entity_domains.workspace.no_description")
          else
            t("maint_core.entity_domains.workspace.not_in_domain_hint")
          end
        end

        def entities
          @entities ||= current.items.map(&:entity).select { |entity| matches?(entity) }
        end

        def filtered? = query.present? || kind.present?

        def kind_filters
          KIND_FILTERS.map do |value|
            { label: t("maint_core.entity_domains.index.kinds.#{value || 'all'}"),
              path: filter_path(kind: value), active: value == kind }
          end
        end

        def filter_path(**overrides)
          state = { domain_id: (key(current) if current), q: query.presence, kind: kind }.merge(overrides).compact
          helpers.admin_maintenance_entities_path(customer_id, state)
        end

        def rail_path(section) = filter_path(domain_id: key(section), q: nil, kind: nil)
        def clear_path = filter_path(q: nil, kind: nil)
        def missing_action_path = filter_path(domain_id: nil, q: nil, kind: nil)

        def new_entity_path = helpers.new_admin_maintenance_entity_path(customer_id, domain_id: domain.id)

        def kind_badge(entity)
          entity.bridge_entity? ? [:info, t("common.labels.bridge")] : [:default, t("common.labels.normal")]
        end

        def entity_tile_class(entity)
          entity.bridge_entity? ? "bg-info-subtle text-info" : "bg-accent-subtle text-accent-text"
        end

        def subtitle(entity) = entity.description.presence || entity.name
        def attributes_count(entity) = Array(entity.property_schema_json).length

        def entity_path(entity) = helpers.admin_maintenance_entity_path(customer_id, entity)
        def edit_entity_path(entity) = helpers.edit_admin_maintenance_entity_path(customer_id, entity)

        def entity_menu(entity)
          items = [
            { label: t("maint_core.nav.versions"), path: "#",
              data: { turbo: "false", action: "versions#open", "versions-id-param": entity.id,
                      "versions-name-param": entity.display_label } },
            { label: t("maint_core.entity_domains.index.move"),
              path: helpers.edit_admin_maintenance_entity_domain_membership_path(customer_id, entity) }
          ]
          if helpers.can_copy_definition?(entity)
            items << { label: t("common.actions.copy"), path: helpers.admin_maintenance_entity_copy_path(customer_id, entity) }
          end
          if helpers.can_destroy_definition?(entity)
            items << :separator
            items << { label: t("common.actions.delete"), path: entity_path(entity), method: :delete, tone: :danger,
                       data: { turbo_confirm: t("maint_core.entities.index.delete_confirm", name: entity.display_label) } }
          end
          items
        end

        def empty_title = t("maint_core.entity_domains.workspace.no_domains_title")
        def empty_description = t("maint_core.entity_domains.workspace.no_domains_description")

        private

        def matches?(entity)
          return false if kind && (kind == "bridge") != entity.bridge_entity?
          return true if query.empty?

          needle = query.downcase
          [entity.display_label, entity.name].any? { |text| text.to_s.downcase.include?(needle) }
        end
      end
    end
  end
end
