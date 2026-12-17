# frozen_string_literal: true

# Help landing page: contact support (or, for the platform owner, the support
# desk settings), recent tickets, and the customer guide index.
class HelpHomeComponent < ApplicationComponent
  def initialize(user:, customer_id:, recent_tickets:, guide_groups:)
    @user = user
    @customer_id = customer_id
    @recent_tickets = recent_tickets
    @guide_groups = guide_groups
  end

  attr_reader :customer_id

  def requester? = Support::Access.requester?(@user, customer_id)
  def can_open_ticket? = Support::Access.can_open_ticket?(@user, customer_id)
  def show_desk? = @user&.platform_owner? == true

  def tickets = @tickets ||= Array(@recent_tickets)
  def guide_groups = Array(@guide_groups)

  def unread?(ticket) = ticket.unread_for?(@user)

  def ticket_path(ticket) = helpers.admin_support_ticket_path(customer_id, ticket)
  def tickets_path = helpers.admin_support_tickets_path(customer_id)
  def docs_path = helpers.admin_help_docs_path(customer_id, locale: I18n.locale)
  def desk_path = helpers.admin_maintenance_platform_support_desk_path(Authentication::User::PLATFORM_CUSTOMER_ID)

  def group_label(group) = I18n.t("customer_docs.groups.#{group.key}")
  def number_label(ticket) = I18n.t("support.ui.thread.number", number: ticket.number)
  def last_update_label(ticket) = I18n.l(ticket.last_article_at || ticket.created_at, format: :short)
end
