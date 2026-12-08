# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Radio chooser for a stored page skeleton key: a searchable, category
    # filtered list beside a live preview of the checked skeleton. The preview
    # is the platform preview page in embed mode, so it renders exactly like a
    # real page at desktop or phone width.
    class PickerComponent < ApplicationComponent
      CATEGORIES = PageSkeleton::CATEGORIES

      def initialize(name:, selected:, skeletons:, blank_label:, id_prefix: "page-skeleton")
        @name = name
        @selected = selected.to_s
        @skeletons = Array(skeletons)
        @blank_label = blank_label
        @id_prefix = id_prefix
      end

      attr_reader :name, :selected, :skeletons, :blank_label, :id_prefix

      def selected_skeleton
        return @selected_skeleton if defined?(@selected_skeleton)

        @selected_skeleton = skeletons.find { |skeleton| skeleton.key == selected }
      end

      def none_selected?
        selected_skeleton.nil?
      end

      def option_id(key = nil)
        "#{id_prefix}-option-#{key.presence || 'none'}"
      end

      def heading_id
        "#{id_prefix}-picker-heading"
      end

      def category_filters
        counts = skeletons.map(&:category).tally
        CATEGORIES.filter_map do |category|
          count = counts.fetch(category, 0)
          { id: category, label: category_label(category), count: count } if count.positive?
        end
      end

      def category_label(category)
        I18n.t("page_skeletons.categories.#{category}")
      end

      def search_text(skeleton)
        [skeleton.display_name, skeleton.key, skeleton.source_style].compact_blank.join(" ").downcase
      end

      def option_data(skeleton)
        {
          page_skeleton_picker_target: "option",
          action: "change->page-skeleton-picker#select",
          name: skeleton.display_name,
          description: skeleton.display_description.to_s,
          preview_url: embed_url(skeleton),
          full_url: full_url(skeleton)
        }
      end

      def none_option_data
        {
          page_skeleton_picker_target: "option",
          action: "change->page-skeleton-picker#select",
          name: I18n.t("platform_page_skeletons.domain.picker.none_title"),
          description: I18n.t("platform_page_skeletons.domain.picker.none_description")
        }
      end

      def initial_frame_src
        selected_skeleton ? embed_url(selected_skeleton) : nil
      end

      def initial_full_url
        selected_skeleton ? full_url(selected_skeleton) : nil
      end

      def frame_title
        I18n.t("platform_page_skeletons.domain.picker.frame_title", name: selected_skeleton&.display_name || blank_label)
      end

      def filter_button_class
        "inline-flex h-8 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full px-3 text-xs font-medium " \
          "text-text-secondary ring-1 ring-inset ring-border-subtle transition-colors duration-150 hover:bg-surface-hover " \
          "hover:text-text-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent " \
          "aria-pressed:bg-accent-subtle aria-pressed:text-accent-text aria-pressed:ring-accent-muted"
      end

      def device_button_class
        "inline-flex h-7 items-center gap-1.5 rounded-md px-2.5 text-xs font-medium text-text-secondary transition-colors " \
          "duration-150 hover:text-text-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent " \
          "aria-pressed:bg-surface aria-pressed:text-text-primary aria-pressed:shadow-xs"
      end

      def row_class
        "group/row flex cursor-pointer items-center gap-3 rounded-lg px-3 py-2.5 ring-1 ring-inset ring-transparent " \
          "transition-colors duration-150 hover:bg-surface-hover has-[:checked]:bg-accent-subtle " \
          "has-[:checked]:ring-accent-muted has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-accent"
      end

      private

      def embed_url(skeleton)
        helpers.preview_admin_maintenance_platform_page_skeleton_path(platform_customer_id, skeleton.key, embed: 1)
      end

      def full_url(skeleton)
        helpers.preview_admin_maintenance_platform_page_skeleton_path(platform_customer_id, skeleton.key)
      end

      def platform_customer_id
        Authentication::User::PLATFORM_CUSTOMER_ID
      end
    end
  end
end
