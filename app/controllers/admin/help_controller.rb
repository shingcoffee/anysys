# frozen_string_literal: true

module Admin
  # Help home: contact support, recent tickets, and the customer guides.
  # RouteAuthorization already requires admin_or_owner? on /:cid/admin/*.
  class HelpController < ApplicationController
    RECENT_TICKETS = 5

    def show
      @recent_tickets = recent_tickets
      @guide_groups = CustomerDocs::Repository.new(
        customer_id: current_customer_id, locale: current_locale, route_options: { locale: current_locale }
      ).guide_groups
    end

    private

    def recent_tickets
      return SupportTicket.none unless ::Support::Access.requester?(current_user, current_customer_id)

      SupportTicket.for_customer(current_customer_id).includes(:reads).newest_first.limit(RECENT_TICKETS)
    end
  end
end
