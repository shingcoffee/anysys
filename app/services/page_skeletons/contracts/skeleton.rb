# frozen_string_literal: true

require "reform/form"

module PageSkeletons
  module Contracts
    class Skeleton < Reform::Form
      FRAMES = [PageSkeletons::AUTO, *PageSkeletons::KEYS].freeze

      property :key
      property :name
      property :description
      property :category
      property :frame
      property :position
      property :archived
      property :tokens

      validate :key_allowed
      validate :name_allowed
      validate :description_length
      validate :category_allowed
      validate :frame_allowed
      validate :tokens_allowed

      private

      def key_allowed
        token = key.to_s.strip
        if model.persisted?
          return if token == model.key.to_s

          return errors.add(:key, I18n.t("page_skeletons.errors.key_immutable"))
        end

        unless token.match?(PageSkeleton::KEY_FORMAT)
          return errors.add(:key, I18n.t("page_skeletons.errors.key"))
        end
        if PageSkeleton::RESERVED_KEYS.include?(token)
          return errors.add(:key, I18n.t("page_skeletons.errors.reserved_key"))
        end
        return unless PageSkeleton.where(key: token).where.not(id: model.id).exists?

        errors.add(:key, I18n.t("page_skeletons.errors.key_taken"))
      end

      def name_allowed
        value = name.to_s.strip
        return errors.add(:name, I18n.t("page_skeletons.errors.name")) if value.blank? || value.length > 80
      end

      def description_length
        text = description.to_s
        return if text.length <= 280

        errors.add(:description, I18n.t("page_skeletons.errors.description"))
      end

      def category_allowed
        return if PageSkeleton::CATEGORIES.include?(category.to_s)

        errors.add(:category, I18n.t("page_skeletons.errors.category"))
      end

      def frame_allowed
        return if FRAMES.include?(frame.to_s)

        errors.add(:frame, I18n.t("page_skeletons.errors.frame"))
      end

      def tokens_allowed
        hash = tokens.is_a?(Hash) ? tokens.stringify_keys : nil
        return errors.add(:tokens, I18n.t("page_skeletons.errors.tokens")) unless hash

        hash.each do |token, value|
          allowed = Tokens::OPTIONS[token]
          next if allowed&.include?(value.to_s)

          return errors.add(:tokens, I18n.t("page_skeletons.errors.tokens"))
        end
      end
    end
  end
end
