# frozen_string_literal: true

module Admin
  module Maintenance
    module DomainWorkspace
      # Sticky domain rail (desktop) and horizontally scrolling chips (mobile).
      class RailComponent < ApplicationComponent
        Entry = Data.define(:key, :title, :dot_class, :meta, :count, :path, :active)

        attr_reader :entries, :new_domain_path, :domain_count

        def initialize(entries:, new_domain_path:, domain_count:)
          @entries = Array(entries)
          @new_domain_path = new_domain_path
          @domain_count = domain_count
        end
      end
    end
  end
end
