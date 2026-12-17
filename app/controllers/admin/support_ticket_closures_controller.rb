# frozen_string_literal: true

module Admin
  # Tenant-admin ticket close. RouteAuthorization already requires
  # admin_or_owner? on /:cid/admin/*. CloseTicket refuses platform owners.
  class SupportTicketClosuresController < ApplicationController
    include SupportTicketScoped

    def create
      result = ::Support::Activities::CloseTicket.call(ticket: support_ticket, user: current_user)
      redirect_to_support_ticket(result, notice: t("support.flash.closed"))
    end
  end
end
