# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Platform-owner catalog of page skeletons (visual styles + preferred frames).
    class GalleryComponent < ApplicationComponent
      CATEGORIES = %w[general landing mobile].freeze

      def initialize(skeletons:, customer_id:, category: nil, query: nil, show_archived: false)
        @skeletons = skeletons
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
        key = value.to_s.presence || "auto"
        I18n.t("page_skeletons.catalog.#{key}.name", default: key)
      end

      def skin_for(skeleton)
        Skin.for(skeleton.style)
      end

      def empty?
        Array(skeletons).none?
      end

      def filter_items
        CATEGORIES.map do |item|
          {
            id: item,
            label: category_label(item),
            path: index_path(category: item, q: query.presence, archived: archived_param)
          }
        end
      end

      def all_filter_path
        index_path(category: nil, q: query.presence, archived: archived_param)
      end

      def archived_toggle_path
        index_path(category: category, q: query.presence, archived: show_archived? ? nil : "1")
      end

      private

      def index_params
        { category: category, q: query.presence, archived: archived_param }
      end

      def archived_param
        show_archived? ? "1" : nil
      end
    end
  end
end
