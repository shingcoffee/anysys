# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Full-size owner preview: the website catalog preview bar (frames as the
    # switcher) above the live frame around the sample form. +embed+ drops
    # the bar so pickers can show the bare page in an iframe.
    class PreviewComponent < ApplicationComponent
      PreviewPage = Struct.new(:configuration_json, :name, keyword_init: true)

      def initialize(skeleton:, layout:, frame:, frames:, customer_id:, embed: false)
        @skeleton = skeleton
        @layout = layout
        @frame = frame.to_s.presence || skeleton.frame.to_s
        @frames = Array(frames)
        @customer_id = customer_id
        @embed = embed
      end

      attr_reader :skeleton, :layout, :frame, :frames, :customer_id

      def embed?
        @embed
      end

      def index_path
        helpers.admin_maintenance_platform_page_skeletons_path(customer_id)
      end

      def edit_path
        helpers.edit_admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key)
      end

      def preview_path(frame_key)
        helpers.preview_admin_maintenance_platform_page_skeleton_path(customer_id, skeleton.key, frame: frame_key)
      end

      def frame_pages
        frames.map do |item|
          key = item.to_s
          { "title" => I18n.t("page_skeletons.catalog.#{key}.name", default: key), "slug" => key }
        end
      end

      def frame_path
        ->(key) { preview_path(key) }
      end

      def preview_page
        @preview_page ||= PreviewPage.new(
          configuration_json: { "theme" => layout.theme || {} },
          name: skeleton.display_name
        )
      end

      def brand_name
        I18n.t("platform_page_skeletons.preview.sample.brand")
      end
    end
  end
end
