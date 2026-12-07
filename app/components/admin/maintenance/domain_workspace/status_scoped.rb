# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Shared launched/draft filtering for the pages, flowcharts and journeys
      # domain workspaces. Each resource supplies index_path_helper, count_i18n_key,
      # ungrouped_hint_key, item_record, and launched?.
      module StatusScoped
        STATUS_FILTERS = [nil, "launched", "draft"].freeze

        attr_reader :query, :status

        def stats
          launched = current.items.count { |item| launched?(item_record(item)) }
          [
            t(count_i18n_key, count: current.items.size),
            t("maint_core.domain_workspace.stats.launched_count", count: launched),
            t("maint_core.domain_workspace.stats.draft_count", count: current.items.size - launched)
          ]
        end

        def header_description
          if domain
            domain.description.presence || t("maint_core.entity_domains.workspace.no_description")
          else
            t(ungrouped_hint_key)
          end
        end

        # Records outside any domain stay listed while the customer has no domain yet.
        def no_domains? = rail_sections.empty?

        def filtered? = query.present? || status.present?

        def status_filters
          STATUS_FILTERS.map do |value|
            { label: value ? t("common.status.#{value}") : t("maint_core.entity_domains.index.kinds.all"),
              path: filter_path(status: value), active: value == status }
          end
        end

        def filter_path(**overrides)
          state = { domain_id: (key(current) if current), q: query.presence, status: status }.merge(overrides).compact
          helpers.public_send(index_path_helper, customer_id, state)
        end

        def rail_path(section) = filter_path(domain_id: key(section), q: nil, status: nil)
        def clear_path = filter_path(q: nil, status: nil)
        def missing_action_path = filter_path(domain_id: nil, q: nil, status: nil)

        def rail_meta(section)
          t(count_i18n_key, count: section.items.size)
        end

        def filtered_items
          @filtered_items ||= current.items.select { |item| matches?(item_record(item)) }
        end

        def subtitle(record) = record.description.presence
        def search_texts(record) = [record.name, record.description]
        def launched?(record) = record.launched?
        def status_badge(record)
          launched?(record) ? [:success, t("common.status.launched")] : [:default, t("common.status.draft")]
        end

        def empty_title = t("maint_core.entity_domains.workspace.no_domains_title")
        def empty_description = t("maint_core.domain_workspace.no_domains_description")

        private

        def assign_query_and_status(query:, status:)
          @query = query.to_s.strip
          @status = STATUS_FILTERS.include?(status.to_s) ? status.to_s : nil
        end

        def matches?(record)
          return false if status && (status == "launched") != launched?(record)
          return true if query.empty?

          needle = query.downcase
          search_texts(record).any? { |text| text.to_s.downcase.include?(needle) }
        end
      end
    end
  end
end
