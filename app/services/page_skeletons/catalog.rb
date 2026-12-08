# frozen_string_literal: true

module PageSkeletons
  module Catalog
    module_function

    def keys = KEYS

    def options
      [[I18n.t("page_skeletons.catalog.auto.name"), AUTO], *KEYS.map { |key| [I18n.t("page_skeletons.catalog.#{key}.name"), key] }]
    end

    def frame_options = options

    # +keep+ is the stored key: an archived one stays listed so saving the form
    # does not silently clear it.
    def skeleton_options(keep: nil)
      return [] unless PageSkeleton.table_exists?

      options = PageSkeleton.active.map { |row| [row.display_name, row.key] }
      kept = keep.present? && options.none? { |_, key| key == keep.to_s } && PageSkeleton.find_by(key: keep.to_s)
      return options unless kept

      options + [[I18n.t("platform_page_skeletons.options.archived", name: kept.display_name), kept.key]]
    end

    # Records behind +skeleton_options+, for pickers that render each look.
    def skeleton_choices(keep: nil)
      return [] unless PageSkeleton.table_exists?

      choices = PageSkeleton.active.to_a
      return choices if keep.blank? || choices.any? { |row| row.key == keep.to_s }

      choices + PageSkeleton.where(key: keep.to_s).to_a
    end

    def icon_options
      ICONS.map { |icon| [I18n.t("page_skeletons.icons.#{icon}"), icon] }
    end
  end
end
