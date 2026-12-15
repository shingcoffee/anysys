# frozen_string_literal: true

module Admin
  # Source of the frame a live banner update pushes (see
  # Banners::StackComponent.refresh_frame). The viewer's browser fetches it, so
  # the stack resolves with their session, tenant context and current page.
  class BannersController < ApplicationController
    dashboard_menu_item :maintenance

    def show
      context = Banners::Context.for_request(
        user: current_user, customer: current_customer, request_path: referer_path
      )
      render Banners::StackComponent.new(context: context), layout: false
    end

    private

    # The frame request comes from the page being viewed; only a same-host
    # referer is trusted, and only to decide which banners render.
    def referer_path
      uri = URI.parse(request.referer.to_s)
      uri.path.presence if uri.host == request.host
    rescue URI::InvalidURIError
      nil
    end
  end
end
