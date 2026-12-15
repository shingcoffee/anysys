# frozen_string_literal: true

module Admin
  # Persistent per-user dismissal of the admin-chrome banner stack.
  # Lives under /:cid/admin/ (tenant admin), not /admin/maintenance/platform/ —
  # every tenant admin must be able to POST it. RouteAuthorization already
  # requires admin_or_owner? on this prefix.
  class BannerDismissalsController < ApplicationController
    dashboard_menu_item :maintenance

    def create
      # Forged or unknown keys are harmless: Dismiss only writes keys the
      # viewer can currently see.
      Banners::Activities::Dismiss.call(context: banner_context, key: params[:key].to_s)

      respond_to do |format|
        format.turbo_stream { render turbo_stream: replace_banner_stack }
        format.html { redirect_back fallback_location: admin_dashboard_path(current_customer_id) }
      end
    end

    private

    # Re-renders the whole stack rather than removing one strip, so the next
    # queued banner slides up into the freed slot immediately. A fresh Context
    # reloads dismissed keys after Dismiss writes.
    def replace_banner_stack
      turbo_stream.replace(
        Banners::StackComponent::DOM_ID,
        render_to_string(Banners::StackComponent.new(context: banner_context), layout: false)
      )
    end

    def banner_context
      Banners::Context.for_request(
        user: current_user,
        customer: current_customer,
        request_path: page_path
      )
    end

    # `path` only decides which banners render on this page (e.g. hide billing
    # prompts on billing settings). Protocol-relative and absolute URLs are
    # dropped so they cannot be treated as a page path.
    def page_path
      raw = params[:path]
      return raw if raw.is_a?(String) && raw.start_with?("/") && !raw.start_with?("//")

      nil
    end
  end
end
