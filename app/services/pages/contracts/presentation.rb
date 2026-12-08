# frozen_string_literal: true

require "reform/form"

module Pages
  module Contracts
    class Presentation < Reform::Form
      Input = Struct.new(:skeleton, :eyebrow, :title, :subtitle, :highlights, :note, :page_skeleton, keyword_init: true)

      ALLOWED_SKELETONS = (PageSkeletons::KEYS + [PageSkeletons::AUTO]).freeze

      property :skeleton
      property :eyebrow
      property :title
      property :subtitle
      property :highlights
      property :note
      property :page_skeleton

      validate :skeleton_allowed
      validate :page_skeleton_allowed
      validate :string_lengths
      validate :highlights_allowed

      private

      def skeleton_allowed
        return if skeleton.blank? || ALLOWED_SKELETONS.include?(skeleton.to_s)

        errors.add(:skeleton, I18n.t("page_skeletons.errors.skeleton"))
      end

      # Archived skeletons stay valid here so pages naming one keep saving;
      # rendering falls back past them and new assignments require active ones.
      def page_skeleton_allowed
        token = page_skeleton.to_s.strip
        return if token.blank? || token == "none" || token == "domain"
        return if PageSkeleton.table_exists? && PageSkeleton.exists?(key: token)

        errors.add(:page_skeleton, I18n.t("page_skeletons.errors.page_skeleton"))
      end

      def string_lengths
        add_length_error(:eyebrow, PageSkeletons::LIMITS[:eyebrow])
        add_length_error(:title, PageSkeletons::LIMITS[:title])
        add_length_error(:subtitle, PageSkeletons::LIMITS[:subtitle])
        add_length_error(:note, PageSkeletons::LIMITS[:note])
      end

      def add_length_error(attribute, limit)
        value = public_send(attribute)
        return if value.nil? || !value.is_a?(String) || value.length <= limit

        errors.add(attribute, I18n.t("page_skeletons.errors.#{attribute}"))
      end

      def highlights_allowed
        return if highlights.nil?
        return errors.add(:highlights, I18n.t("page_skeletons.errors.highlights")) unless highlights.is_a?(Array)
        return errors.add(:highlights, I18n.t("page_skeletons.errors.highlights")) if highlights.size > PageSkeletons::LIMITS[:highlights]

        highlights.each do |row|
          next errors.add(:highlights, I18n.t("page_skeletons.errors.highlights")) unless row.is_a?(Hash)

          item = row.stringify_keys
          icon = item["icon"]
          if icon.present? && !PageSkeletons::ICONS.include?(icon.to_s)
            errors.add(:highlights, I18n.t("page_skeletons.errors.icon"))
          end
          if item["title"].is_a?(String) && item["title"].length > PageSkeletons::LIMITS[:highlight_title]
            errors.add(:highlights, I18n.t("page_skeletons.errors.highlight_title"))
          end
          if item["body"].is_a?(String) && item["body"].length > PageSkeletons::LIMITS[:highlight_body]
            errors.add(:highlights, I18n.t("page_skeletons.errors.highlight_body"))
          end
        end
      end
    end
  end
end
