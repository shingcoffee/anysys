# frozen_string_literal: true

require_relative "navigation/item"

module Member
  module Navigation
    # Rendered in the sidebar's Account group, below the main menu.
    ACCOUNT_KEYS = %i[builtin_profile builtin_security].freeze

    def self.items_for(user)
      sections_for(user).first
    end

    def self.account_items_for(user)
      sections_for(user).last
    end

    # [menu items, account items] from a single surface lookup.
    def self.sections_for(user)
      Member::Surfaces
        .for(customer: user.customer)
        .map { |effective| item_from_effective(effective) }
        .select { |item| item.visible_to?(user) }
        .partition { |item| ACCOUNT_KEYS.exclude?(item.key) }
    end

    # Key of the item whose path is the longest match for request_path. The
    # portal root only matches itself, so unrelated member URLs stay unmarked.
    def self.current_key(items, customer:, path:)
      root = "/#{customer.id}/member"
      items
        .select { |item|
          target = item.path_for(customer)
          path == target || (target != root && path.start_with?("#{target}/"))
        }
        .max_by { |item| item.path_for(customer).length }
        &.key
    end

    def self.item_from_effective(effective)
      descriptor = effective.descriptor

      if descriptor.respond_to?(:path_seg)
        Item.new(
          key:     effective.key,
          label:   effective.label,
          icon:    effective.icon,
          group:   group_for(effective),
          path:    ->(customer) {
            seg = descriptor.path_seg.to_s
            seg.empty? ? "/#{customer.id}/member" : "/#{customer.id}/member/#{seg}"
          },
          visible: ->(user) { effective.enabled_for?(user) }
        )
      else
        Item.new(
          key:     effective.key,
          label:   effective.label,
          icon:    effective.icon,
          group:   group_for(effective),
          path:    ->(customer) { "/#{customer.id}/member/#{effective.key}" },
          visible: ->(user) { effective.enabled_for?(user) }
        )
      end
    end

    def self.group_for(effective)
      effective.source_key == :entities ? :records : :menu
    end
  end
end
