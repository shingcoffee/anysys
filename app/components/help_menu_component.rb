# frozen_string_literal: true

class HelpMenuComponent < ApplicationComponent
  ITEM_CLASSES = "w-full flex items-start gap-3 rounded-lg px-3 py-2.5 text-sm hover:bg-surface-hover transition-base group"
  TRIGGER_ID = "help-menu-trigger"

  def initialize(user: nil, customer_id: nil)
    @user = user
    @customer_id = customer_id
  end

  # Members and anonymous visitors have nothing to open here.
  def render? = admin_area?

  def show_contact? = Support::Access.requester?(user, customer_id)
  def contact_available? = Support::Access.can_open_ticket?(user, customer_id)
  def show_tickets? = show_contact?
  def show_desk? = user.platform_owner?

  def unread_count
    @unread_count ||= SupportTicket.for_customer(customer_id).inbox_visible.unread_for(user).count
  end

  def home_path = helpers.admin_help_path(customer_id)
  def tickets_path = helpers.admin_support_tickets_path(customer_id)
  def docs_path = helpers.admin_help_docs_path(customer_id, locale: I18n.locale)
  def desk_path = helpers.admin_maintenance_platform_support_desk_path(Authentication::User::PLATFORM_CUSTOMER_ID)

  private

  attr_reader :user, :customer_id

  def admin_area? = user&.admin_or_owner? && customer_id.present?
end
