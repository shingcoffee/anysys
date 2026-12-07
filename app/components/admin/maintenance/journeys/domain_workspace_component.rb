# frozen_string_literal: true

module Admin
  module Maintenance
    module Journeys
      # Journeys index for the platform owner, one domain at a time: the domain
      # rail, then that domain's journeys and how they connect.
      class DomainWorkspaceComponent < ApplicationComponent
        include Admin::Maintenance::DomainWorkspace::Selection
        include Admin::Maintenance::DomainWorkspace::StatusScoped

        FRAME_ID = "journey-domains"

        attr_reader :customer_id

        def initialize(sections:, customer_id:, selected: nil, query: nil, status: nil, tab_counts: {})
          @sections = Array(sections)
          @customer_id = customer_id
          @selected = selected.to_s.presence
          @tab_counts = tab_counts || {}
          assign_query_and_status(query: query, status: status)
        end

        def frame_id = FRAME_ID
        def workspace = "journeys"
        def index_path_helper = :admin_maintenance_journeys_path
        def count_i18n_key = "maint_core.entity_domains.workspace.journey_count"
        def ungrouped_hint_key = "maint_core.domain_workspace.journeys.not_in_domain_hint"
        def item_record(item) = item.journey

        def journeys = @journeys ||= current.items.map { |item| item_record(item) }
        def filtered_journeys = @filtered_journeys ||= filtered_items.map { |item| item_record(item) }

        def new_journey_path = helpers.new_admin_maintenance_journey_path(customer_id, domain_id: domain.id)
        def generate_journey_path = helpers.generate_admin_maintenance_journeys_path(customer_id, domain_id: domain.id)

        def search_texts(record) = [record.name, record.key, record.description]
      end
    end
  end
end
