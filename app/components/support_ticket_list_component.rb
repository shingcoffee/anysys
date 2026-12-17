# frozen_string_literal: true

class SupportTicketListComponent < ApplicationComponent
  def initialize(tickets:, viewer:, customer_id:)
    @tickets = tickets
    @viewer = viewer
    @customer_id = customer_id
  end

  attr_reader :tickets, :viewer, :customer_id

  def ticket_rows
    Array(tickets)
  end

  def empty? = ticket_rows.empty?

  # The dialog itself lives in the top-bar Help menu under the same rule.
  def can_compose? = Support::Access.can_open_ticket?(viewer, customer_id)

  def ticket_path(ticket)
    helpers.admin_support_ticket_path(customer_id, ticket)
  end

  # Memoized: each ticket renders in both the mobile and the desktop list.
  def unread?(ticket)
    @unread ||= {}
    @unread.fetch(ticket.id) { @unread[ticket.id] = viewer.present? && ticket.unread_for?(viewer) }
  end

  def last_update_label(ticket)
    I18n.l(ticket.last_article_at || ticket.created_at, format: :short)
  end

  def number_label(ticket)
    I18n.t("support.ui.thread.number", number: ticket.number)
  end
end
