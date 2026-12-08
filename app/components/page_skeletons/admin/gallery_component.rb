# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Platform-owner catalog of page skeletons (visual styles + preferred
    # frames), laid out like the website layout catalog: counted category
    # chips, category groups, and live thumbnail cards.
    class GalleryComponent < ApplicationComponent
      CATEGORIES = PageSkeleton::CATEGORIES
      # Token chips shown under each card, in order.
      CHIP_TOKENS = %w[type surface].freeze

      # +skeletons+ is already narrowed by search and the archived toggle; the
      # category filter applies here so each chip can show its count.
      def initialize(skeletons:, customer_id:, category: nil, query: nil, show_archived: false)
        @skeletons = Array(skeletons)
        @customer_id = customer_id
        @category = category.to_s.presence
        @query = query.to_s
        @show_archived = show_archived
      end

      attr_reader :skeletons, :customer_id, :category, :query

      def show_archived?
        @show_archived
      end

      def search_path
        helpers.admin_maintenance_platform_page_skeletons_path(customer_id)
      end

      def index_path(**extra)
        helpers.admin_maintenance_platform_page_skeletons_path(customer_id, **index_params.merge(extra).compact_blank)
      end

      def new_path
        helpers.new_admin_maintenance_platform_page_skeleton_path(customer_id)
      end

      def edit_path(skeleton)
        helpers.edit_admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key)
      end

      def preview_path(skeleton)
        helpers.preview_admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key)
      end

      def category_label(value)
        I18n.t("page_skeletons.categories.#{value}")
      end

      def frame_label(value)
        key = value.to_s.presence || PageSkeletons::AUTO
        I18n.t("page_skeletons.catalog.#{key}.name", default: key)
      end

      def chip_labels(skeleton)
        tokens = skeleton.style.tokens
        [frame_label(skeleton.frame), *CHIP_TOKENS.map { |token| I18n.t("page_skeletons.tokens.#{token}.values.#{tokens[token]}") }]
      end

      def filtered_skeletons
        return skeletons if category.blank?

        skeletons.select { |skeleton| skeleton.category == category }
      end

      def grouped_skeletons
        @grouped_skeletons ||= begin
          groups = filtered_skeletons.group_by(&:category)
          CATEGORIES.filter_map { |item| [item, groups[item]] if groups[item] }
        end
      end

      def show_group_headings?
        category.blank? && grouped_skeletons.size > 1
      end

      def empty?
        filtered_skeletons.empty?
      end

      def filtered?
        category.present? || query.present?
      end

      def filter_items
        counts = skeletons.map(&:category).tally
        CATEGORIES.map do |item|
          {
            id: item,
            label: category_label(item),
            count: counts.fetch(item, 0),
            path: index_path(category: item)
          }
        end
      end

      def all_count
        skeletons.size
      end

      def all_filter_path
        index_path(category: nil)
      end

      def archived_toggle_path
        index_path(archived: show_archived? ? nil : "1")
      end

      def archived_toggle_class
        base = "inline-flex h-10 shrink-0 items-center justify-center gap-2 whitespace-nowrap rounded-lg px-3 text-sm font-medium transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent"
        if show_archived?
          "#{base} bg-accent-subtle text-accent-text ring-1 ring-inset ring-accent-muted hover:bg-accent-muted/60"
        else
          "#{base} bg-surface text-text-secondary ring-1 ring-inset ring-border-subtle hover:bg-surface-hover hover:text-text-primary"
        end
      end

      private

      def index_params
        { category: category, q: query.presence, archived: (show_archived? ? "1" : nil) }
      end
    end
  end
end
