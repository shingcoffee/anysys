# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Outer shell shared by the owner domain workspaces: empty-domain
      # start state, or turbo-frame + rail + yielded main column.
      class LayoutComponent < ApplicationComponent
        attr_reader :workspace, :frame_id, :entries, :new_domain_path, :domain_count,
                    :empty_title, :empty_description

        def initialize(workspace:, frame_id:, entries:, new_domain_path:, domain_count:,
                       no_domains: false, empty_title: nil, empty_description: nil)
          @workspace = workspace
          @frame_id = frame_id
          @entries = entries
          @new_domain_path = new_domain_path
          @domain_count = domain_count
          @no_domains = no_domains
          @empty_title = empty_title
          @empty_description = empty_description
        end

        def no_domains? = @no_domains
      end
    end
  end
end
