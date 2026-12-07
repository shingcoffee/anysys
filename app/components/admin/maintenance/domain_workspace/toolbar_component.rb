# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Search + segmented filter strip used by each domain resource table.
      class ToolbarComponent < ApplicationComponent
        attr_reader :title, :count, :heading_id, :search_id, :search_label, :search_placeholder,
                    :query, :hidden, :form_action, :filters, :filter_aria

        def initialize(title:, count:, heading_id:, search_id:, search_label:, search_placeholder:,
                       query:, hidden:, form_action:, filters:, filter_aria:)
          @title = title
          @count = count
          @heading_id = heading_id
          @search_id = search_id
          @search_label = search_label
          @search_placeholder = search_placeholder
          @query = query
          @hidden = hidden.to_h.compact
          @form_action = form_action
          @filters = Array(filters)
          @filter_aria = filter_aria
        end
      end
    end
  end
end
