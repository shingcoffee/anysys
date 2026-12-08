# frozen_string_literal: true

require "reform/form"

module EntityDomains
  module Contracts
    class EntityDomain < Reform::Form
      property :name
      property :description
      property :color
      property :page_skeleton_key

      validates :name, presence: true, length: { maximum: 100 }
      validates :description, length: { maximum: 500 }
      validates :color, inclusion: { in: ::EntityDomain::COLORS }

      validate :name_uniqueness
      validate :page_skeleton_allowed

      private

      def name_uniqueness
        return if name.blank?

        scope = ::EntityDomain.for_customer(model.customer_id).where("LOWER(name) = ?", name.downcase)
        scope = scope.where.not(id: model.id) if model.persisted?
        errors.add(:name, I18n.t("maint_core.entity_domains.errors.name_taken")) if scope.exists?
      end

      def page_skeleton_allowed
        token = page_skeleton_key.to_s.strip
        return if token.blank?
        return if model.persisted? && token == model.page_skeleton_key_in_database.to_s
        return if PageSkeleton.table_exists? && PageSkeleton.active.exists?(key: token)

        errors.add(:page_skeleton_key, I18n.t("maint_core.entity_domains.errors.page_skeleton"))
      end
    end
  end
end
