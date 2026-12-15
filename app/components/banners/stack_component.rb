# frozen_string_literal: true

module Banners
  # Full-bleed admin-shell stack of resolved banners. Occupies normal column
  # flow (not sticky) above the topbar.
  #
  # The frame is rendered even when there is nothing to show: dismissals and
  # live updates replace it, so it has to stay in the DOM for the next one to
  # land. `target="_top"` keeps banner links navigating the whole page.
  class StackComponent < ApplicationComponent
    DOM_ID = "app-banners"
    FRAME_CLASS = "flex w-full flex-col"

    # What a live update pushes: an empty frame that each browser re-fetches
    # with its own session and page, so request-dependent sources (acting-as,
    # path-hidden prompts) render exactly as on a full page load.
    def self.refresh_frame(customer_id:)
      ApplicationController.helpers.tag.turbo_frame(
        id: DOM_ID,
        src: Rails.application.routes.url_helpers.admin_banners_path(customer_id),
        target: "_top",
        class: FRAME_CLASS,
        aria: { live: "polite" }
      )
    end

    def initialize(context:)
      @context = context
    end

    attr_reader :context

    def render?
      context.viewer?
    end

    def messages
      @messages ||= Banners::Resolver.call(context)
    end

    def dismiss_url
      helpers.admin_banner_dismissals_path(context.customer.id)
    end
  end
end
