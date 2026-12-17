# frozen_string_literal: true

module Admin
  # Lookup and result redirects for controllers nested under a tenant's
  # support ticket.
  module SupportTicketScoped
    extend ActiveSupport::Concern

    private

    def support_ticket
      @support_ticket ||= SupportTicket.for_customer(current_customer_id).find(params[:support_ticket_id])
    end

    def redirect_to_support_ticket(result, notice: nil)
      path = admin_support_ticket_path(current_customer_id, support_ticket)
      if result.success?
        redirect_to path, notice: notice
      else
        redirect_back fallback_location: path, alert: result.messages.to_sentence
      end
    end
  end
end
