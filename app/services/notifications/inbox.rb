# frozen_string_literal: true

module Notifications
  # Unified admin-chrome bell: platform announcements plus help tickets.
  class Inbox
    include Rails.application.routes.url_helpers

    Item = Struct.new(
      :kind, :id, :title, :body, :unread, :occurred_at, :href, :subtitle,
      :link_url, :mark_read_param, :mark_read_value,
      keyword_init: true
    )

    LIMIT = 50

    def self.for_viewer(user:, customer_id:, now: Time.current)
      new(user: user, customer_id: customer_id, now: now).items
    end

    def initialize(user:, customer_id:, now: Time.current)
      @user = user
      @customer_id = customer_id
      @now = now
    end

    def items
      (announcement_items + help_items)
        .sort_by { |item| [ item.unread ? 0 : 1, -(item.occurred_at&.to_i || 0), -item.id.to_i ] }
        .first(LIMIT)
    end

    def visible_support_ticket(id)
      return nil if id.blank? || user.blank?

      help_scope.find_by(id: id)
    end

    def thread_path_for(ticket)
      help_href(ticket)
    end

    private

    attr_reader :user, :customer_id, :now

    def announcement_items
      return [] if user.blank? || customer_id.blank?

      inbox = PlatformAnnouncements::InboxResolver.for_viewer(user: user, customer_id: customer_id, now: now)
      read_ids = inbox.read_ids.to_set
      inbox.announcements.map do |row|
        Item.new(
          kind: :announcement,
          id: row.id,
          title: row.title,
          body: row.body_for(I18n.locale),
          unread: read_ids.exclude?(row.id),
          occurred_at: row.created_at,
          href: nil,
          subtitle: nil,
          link_url: row.link_url.presence,
          mark_read_param: :platform_announcement_id,
          mark_read_value: row.id
        )
      end
    end

    def help_items
      return [] if user.blank?

      help_scope.includes(:reads).newest_first.limit(LIMIT).map { |ticket| help_item(ticket) }
    end

    def help_scope
      return SupportTicket.none unless Support::Access.requester?(user, customer_id)

      SupportTicket.unscoped_by_tenant.inbox_visible(now).where(customer_id: customer_id)
    end

    def help_item(ticket)
      Item.new(
        kind: :support_ticket,
        id: ticket.id,
        title: ticket.title,
        body: ticket.title,
        unread: ticket.unread_for?(user),
        occurred_at: ticket.last_article_at,
        href: help_href(ticket),
        subtitle: nil,
        link_url: nil,
        mark_read_param: :support_ticket_id,
        mark_read_value: ticket.id
      )
    end

    def help_href(ticket)
      admin_support_ticket_path(ticket.customer_id, ticket)
    end
  end
end
