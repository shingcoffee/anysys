# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Shared rail/header selection for the owner domain workspace: every
      # customer domain, then an optional trailing ungrouped section.
      module Selection
        UNGROUPED = "ungrouped"

        def domain_sections = @domain_sections ||= @sections.reject(&:ungrouped?)
        def rail_sections = domain_sections + Array(@sections.find(&:ungrouped?))
        def no_domains? = domain_sections.empty?

        # The selected section, the first domain when none is chosen, or nil
        # when the chosen one no longer exists.
        def current
          return @current if defined?(@current)

          @current = @selected ? rail_sections.find { |section| key(section) == @selected } : rail_sections.first
        end

        def domain = current&.domain
        def key(section) = section.ungrouped? ? UNGROUPED : section.domain.id.to_s
        def active?(section) = section.equal?(current)

        def title(section)
          section.ungrouped? ? t("maint_core.entity_domains.workspace.not_in_domain") : section.domain.name
        end

        def dot_class(section)
          section.ungrouped? ? "bg-warning" : EntityDomainColors.dot(section.domain.color)
        end

        def tile_class
          domain ? EntityDomainColors.tile(domain.color) : nil
        end

        def new_domain_path = helpers.new_admin_maintenance_entity_domain_path(customer_id)
        def tab_counts = @tab_counts || {}

        def current_tab_counts
          zero = EntityDomains::ResourceCounts::Counts::ZERO
          return zero unless current

          tab_counts.transform_keys(&:to_s).fetch(key(current), zero)
        end

        def rail_entries
          rail_sections.map do |section|
            RailComponent::Entry.new(
              key: key(section),
              title: title(section),
              dot_class: dot_class(section),
              meta: rail_meta(section),
              count: section.items.size,
              path: rail_path(section),
              active: active?(section)
            )
          end
        end

        def version_label(record)
          version = record.display_current_version
          version ? "v#{version.version_number}" : t("common.labels.em_dash")
        end

        def updated_text(record)
          t("chrome.admin_table.time_ago", time: helpers.time_ago_in_words(record.updated_at))
        end

        def updated_exact(record) = I18n.l(record.updated_at, format: :long)

        def editable?(record)
          record.customer_owned? || helpers.shared_resources_mode? || record.shared?
        end
      end
    end
  end
end
