# frozen_string_literal: true

module Admin
  # Tenant-admin helpdesk tickets. RouteAuthorization already requires
  # admin_or_owner? on /:cid/admin/*. Platform owners may read but not write.
  class SupportTicketsController < ApplicationController
    def index
      @tickets = customer_tickets.includes(:reads).newest_first
    end

    def show
      @support_ticket = customer_tickets.find(params[:id])
      SupportTicketRead.record!(support_ticket: @support_ticket, user_id: current_user.id)

      result = ::Support::Activities::FetchThread.call(ticket: @support_ticket, viewer: current_user)
      @articles = result.success? ? result.model : []
      @thread_error = result.messages.to_sentence.presence
      @viewer_zammad_user_id = ::Support::ZammadUser.zammad_id_for(current_user)
    end

    def create
      result = ::Support::Activities::CreateTicket.call(customer: current_customer, user: current_user, params: ticket_params)
      if result.success?
        redirect_to admin_support_ticket_path(current_customer_id, result.model), notice: t("support.flash.created")
      else
        redirect_back fallback_location: admin_support_tickets_path(current_customer_id),
                      alert: result.messages.to_sentence
      end
    end

    private

    def customer_tickets
      SupportTicket.for_customer(current_customer_id)
    end

    def ticket_params
      params.require(:support_ticket).permit(:subject, :body, images: [])
    end
  end
end
