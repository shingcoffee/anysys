# frozen_string_literal: true

module Admin
  # Streams a Zammad article attachment through the admin-gated, tenant-scoped
  # request. RouteAuthorization already requires admin_or_owner? on /:cid/admin/*.
  class SupportTicketAttachmentsController < ApplicationController
    include SupportTicketScoped

    INLINE_CONTENT_TYPES = %w[image/png image/jpeg image/gif image/webp].freeze

    def show
      result = ::Support::Activities::FetchAttachment.call(
        ticket: support_ticket, viewer: current_user, article_id: params[:article_id], attachment_id: params[:id]
      )
      return redirect_to_support_ticket(result) unless result.success?

      file = result.model
      response.headers["X-Content-Type-Options"] = "nosniff"
      send_data file[:data],
                filename: file[:filename],
                type: file[:content_type],
                disposition: INLINE_CONTENT_TYPES.include?(file[:content_type]) ? "inline" : "attachment"
    end
  end
end
