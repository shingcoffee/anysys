# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Shared workspace shell: missing-domain card, header + actions, toolbar,
      # empty/no-match states. Each resource yields only its table body.
      class RecordsPanelComponent < ApplicationComponent
        renders_one :header_actions
        renders_one :empty_actions

        attr_reader :source, :current_tab, :records, :heading_id, :search_id, :search_label,
                    :search_placeholder, :hidden, :filters, :filter_aria, :section_role,
                    :no_matches_title, :records_empty_title, :records_empty_hint,
                    :empty_action_path, :empty_action_text

        def initialize(source:, current_tab:, records:, heading_id:, search_id:, search_label:,
                       search_placeholder:, hidden:, filters:, filter_aria:, section_role:,
                       no_matches_title:, records_empty_title:, records_empty_hint:,
                       empty_action_path: nil, empty_action_text: nil)
          @source = source
          @current_tab = current_tab
          @records = Array(records)
          @heading_id = heading_id
          @search_id = search_id
          @search_label = search_label
          @search_placeholder = search_placeholder
          @hidden = hidden
          @filters = filters
          @filter_aria = filter_aria
          @section_role = section_role
          @no_matches_title = no_matches_title
          @records_empty_title = records_empty_title
          @records_empty_hint = records_empty_hint
          @empty_action_path = empty_action_path
          @empty_action_text = empty_action_text
        end

        def nav_title = t("maint_core.nav.#{current_tab}")
        def clear_path = source.clear_path
        def missing_action_path = source.missing_action_path
      end
    end
  end
end
