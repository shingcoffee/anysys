# frozen_string_literal: true

module Admin
module Maintenance
module Platform
  # Catalog of page skeletons (visual style tokens + preferred layout) for
  # dynamic public/member form pages. Owner-gated by RouteAuthorization on
  # the /admin/maintenance/platform/ prefix — do not add a duplicate role filter.
  class PageSkeletonsController < ApplicationController
    dashboard_menu_item :maintenance

    before_action :load_skeleton, only: %i[edit update preview]

    def index
      PageSkeletons::Seeds.sync!
      @category = params[:category] if PageSkeleton::CATEGORIES.include?(params[:category].to_s)
      @query = params[:q].to_s.strip
      @show_archived = params[:archived] == "1"
      @skeletons = filtered_skeletons
    end

    def new
      @skeleton = PageSkeleton.new(
        category: "general",
        frame: "auto",
        tokens: PageSkeletons::Tokens::DEFAULTS
      )
    end

    def create
      @skeleton = PageSkeleton.new
      persist(:created, :new)
    end

    def edit; end

    def update
      persist(:updated, :edit)
    end

    def preview
      @frames = ["auto", *PageSkeletons::KEYS]
      @frame = @frames.include?(params[:frame].to_s) ? params[:frame].to_s : @skeleton.frame
      @layout = PageSkeletons::PreviewLayout.call(skeleton: @skeleton, frame: @frame)
      @embed = params[:embed] == "1"
      render layout: "page_skeleton"
    end

    private

    def load_skeleton
      @skeleton = PageSkeleton.find_by!(key: params[:key])
    end

    def persist(notice_key, fail_view)
      result = PageSkeletons::Activities::Save.call(skeleton: @skeleton, params: skeleton_params)
      @skeleton = result.model if result.respond_to?(:model) && result.model
      if result.success?
        redirect_to admin_maintenance_platform_page_skeletons_path(current_customer_id),
                    notice: t("platform_page_skeletons.flash.#{notice_key}")
      else
        @errors = result.errors.values.flatten
        flash.now[:alert] = t("platform_page_skeletons.flash.save_failed")
        render fail_view, status: :unprocessable_entity
      end
    end

    def skeleton_params
      permitted = params.require(:page_skeleton).permit(
        :key, :name, :description, :category, :frame, :position, :archived,
        tokens: PageSkeletons::Tokens::TOKENS
      )
      permitted = permitted.except(:key) if action_name == "update"
      permitted.to_h
    end

    # The gallery applies the category itself so every category chip can count.
    def filtered_skeletons
      scope = PageSkeleton.order(:position, :id)
      scope = scope.where(archived: false) unless @show_archived
      scope = apply_query(scope) if @query.present?
      scope.to_a
    end

    def apply_query(scope)
      pattern = "%#{PageSkeleton.sanitize_sql_like(@query)}%"
      table = PageSkeleton.arel_table
      scope.where(
        table[:name].matches(pattern, "\\")
          .or(table[:key].matches(pattern, "\\"))
          .or(table[:source_style].matches(pattern, "\\"))
      )
    end
  end
end
end
end
