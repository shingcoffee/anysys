# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Catalog editor for one page skeleton: details + visual token pickers on
    # the left, the skeleton's live thumbnail on the right.
    class FormComponent < ApplicationComponent
      FORM_ID = "page-skeleton-form"

      def initialize(skeleton:, customer_id:, errors: nil)
        @skeleton = skeleton
        @customer_id = customer_id
        @errors = Array(errors)
      end

      attr_reader :skeleton, :customer_id, :errors

      def persisted?
        skeleton.respond_to?(:persisted?) && skeleton.persisted?
      end

      def form_id
        FORM_ID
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

      def heading
        persisted? ? skeleton.display_name : I18n.t("platform_page_skeletons.new.title")
      end

      def heading_description
        if persisted?
          skeleton.display_description.presence || I18n.t("platform_page_skeletons.edit.description", name: skeleton.display_name)
        else
          I18n.t("platform_page_skeletons.new.description")
        end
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

      def token_input_id(token, value)
        "page_skeleton_tokens_#{token}_#{value}"
      end

      def accent_token?(token)
        token == "accent"
      end

      def accent_dot_class(value)
        PageSkeletons::Skin::ACCENT_BAR.fetch(value, PageSkeletons::Skin::ACCENT_BAR["indigo"])
      end

      def token_option_class
        "inline-flex min-h-10 items-center gap-2 rounded-lg bg-surface px-3 text-sm font-medium text-text-secondary " \
          "ring-1 ring-inset ring-border-subtle transition-colors duration-150 hover:bg-surface-hover hover:text-text-primary " \
          "peer-checked:bg-accent-subtle peer-checked:text-accent-text peer-checked:ring-2 peer-checked:ring-accent " \
          "peer-focus-visible:outline-none peer-focus-visible:ring-2 peer-focus-visible:ring-accent peer-focus-visible:ring-offset-2"
      end

      def source_style
        skeleton.source_style.to_s.presence
      end

      def frame_label
        key = skeleton.frame.to_s.presence || PageSkeletons::AUTO
        I18n.t("page_skeletons.catalog.#{key}.name", default: key)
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
