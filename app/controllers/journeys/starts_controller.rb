# frozen_string_literal: true

module Journeys
  # Public URL category: GET /:customer_id/journeys/:key — opens a launched
  # journey's first page for the visitor's audience. No auth guard: the page
  # enforces its own, and its submit starts the run. A journey that opens with
  # a user step starts on Authentication › Users › New, which is admin-only.
  # A signed-in member on a public-only two-page journey whose first public
  # page is a person record and whose second page has a member audience is
  # sent to that second page with no run (a returning donor skipping details).
  class StartsController < ApplicationController
    include PageRendering
    include PageAudienceRouting
    include PageShortcuts::PublicPathContext

    rescue_from ActiveRecord::RecordNotFound, with: :render_unavailable

    def show
      journey = Journey.launched.find_by(customer_id: current_customer_id, key: params[:key].to_s)
      raise ActiveRecord::RecordNotFound unless journey

      path = start_path(journey, page_runtime_audience)
      return redirect_to(path, status: :see_other) if path

      if !user_signed_in? && (journey.visible_to?(EntityAttributeAudience::MEMBER) || journey.steps_definition.user_start)
        store_location_for(:user, request.fullpath)
        return redirect_to(new_user_session_path, alert: t("auth.flash.sign_in_first"))
      end

      raise ActiveRecord::RecordNotFound
    end

    private

    def start_path(journey, audience)
      return returning_member_path(journey) if audience == EntityAttributeAudience::MEMBER && !journey.visible_to?(audience)

      first = journey.steps_definition.first_step
      return unless first && journey.visible_to?(audience)

      if first.user?
        return unless audience == EntityAttributeAudience::ADMIN

        return new_admin_modules_authentication_user_path(current_customer_id, journey: journey.key)
      end

      page = Pages::ActionResolver.page_for(customer_id: current_customer_id, action_key: first.action_key, audience: audience)
      run_surface_path(page, nil) if page
    end

    # Public donation shape: person details, then a member-visible gift page.
    def returning_member_path(journey)
      definition = journey.steps_definition
      return if definition.user_start

      page_steps = definition.page_steps
      return unless page_steps.size == 2

      details = Pages::ActionResolver.page_for(
        customer_id: current_customer_id, action_key: page_steps.first.action_key, audience: EntityAttributeAudience::PUBLIC
      )
      return unless details&.entity&.person?

      gift = Pages::ActionResolver.page_for(
        customer_id: current_customer_id, action_key: page_steps.second.action_key, audience: EntityAttributeAudience::MEMBER
      )
      run_surface_path(gift, nil) if gift
    end

    def render_unavailable
      render plain: t("journeys.runtime.unavailable"), status: :not_found
    end
  end
end
