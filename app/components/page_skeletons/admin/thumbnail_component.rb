# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Scaled live render of a skeleton's preferred frame around the compact
    # sample form, inside the website catalog's browser-window thumbnail.
    class ThumbnailComponent < ApplicationComponent
      def initialize(skeleton:, frame_class: Websites::Admin::CatalogThumbnailComponent::FRAME_CLASS)
        @skeleton = skeleton
        @frame_class = frame_class
      end

      attr_reader :skeleton, :frame_class

      def layout
        @layout ||= PageSkeletons::PreviewLayout.call(skeleton: skeleton)
      end

      def theme
        layout.theme || {}
      end

      def preview_page
        PreviewComponent::PreviewPage.new(configuration_json: { "theme" => theme }, name: skeleton.display_name)
      end

      def dark?
        PageSkeletons::Skin.for(layout.style).dark?
      end

      def brand_name
        I18n.t("platform_page_skeletons.preview.sample.brand")
      end
    end
  end
end
