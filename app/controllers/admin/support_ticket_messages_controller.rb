# frozen_string_literal: true

module Admin
  # Tenant-admin ticket replies. RouteAuthorization already requires
  # admin_or_owner? on /:cid/admin/*. AddReply refuses platform owners.
  class SupportTicketMessagesController < ApplicationController
    include SupportTicketScoped

    def create
      result = ::Support::Activities::AddReply.call(ticket: support_ticket, user: current_user, params: message_params)
      redirect_to_support_ticket(result, notice: t("support.flash.replied"))
    end

    private

    def message_params
      params.require(:support_ticket_message).permit(:body, images: [])
    end
  end
end
