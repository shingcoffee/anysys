# frozen_string_literal: true

module PageSkeletons
  module Admin
    class FormComponent < ApplicationComponent
      def initialize(skeleton:, customer_id:, errors: nil)
        @skeleton = skeleton
        @customer_id = customer_id
        @errors = Array(errors)
      end

      attr_reader :skeleton, :customer_id, :errors

      def persisted?
        skeleton.respond_to?(:persisted?) && skeleton.persisted?
      end

      def form_url
        if persisted?
          helpers.admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key)
        else
          helpers.admin_maintenance_platform_page_skeletons_path(customer_id)
        end
      end

      def form_method
        persisted? ? :patch : :post
      end

      def index_path
        helpers.admin_maintenance_platform_page_skeletons_path(customer_id)
      end

      def preview_path
        return unless persisted?

        helpers.preview_admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key)
      end

      def submit_label
        persisted? ? I18n.t("common.actions.save") : I18n.t("platform_page_skeletons.form.create")
      end

      def category_options
        PageSkeleton::CATEGORIES.map { |value| [I18n.t("page_skeletons.categories.#{value}"), value] }
      end

      def frame_options
        PageSkeletons::Catalog.options
      end

      def token_options
        PageSkeletons::Tokens::OPTIONS
      end

      def token_value(token)
        tokens = skeleton.tokens
        hash = tokens.is_a?(Hash) ? tokens.stringify_keys : {}
        hash[token.to_s].presence || PageSkeletons::Tokens::DEFAULTS[token.to_s]
      end

      def token_label(token)
        I18n.t("page_skeletons.tokens.#{token}.label")
      end

      def token_value_label(token, value)
        I18n.t("page_skeletons.tokens.#{token}.values.#{value}")
      end

      def model_errors
        skeleton.respond_to?(:errors) ? skeleton.errors.full_messages : []
      end

      def alert_messages
        (errors + model_errors).uniq
      end
    end
  end
end
