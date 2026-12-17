# frozen_string_literal: true

# Thin local index of a Zammad ticket. Zammad is the source of truth for the
# thread; this row drives the Help-menu list, unread badges, and the bell.
class SupportTicket < ApplicationRecord
  include TenantScoped

  CLOSED_STATES = %w[closed merged].freeze
  HISTORY_RETENTION = 7.days

  belongs_to :user, class_name: "Authentication::User"
  has_many :reads,
           class_name: "SupportTicketRead",
           inverse_of: :support_ticket,
           dependent: :delete_all

  scope :newest_first, -> { order(last_article_at: :desc, id: :desc) }
  scope :inbox_visible, ->(now = Time.current) {
    retention = now - HISTORY_RETENTION
    openish = where.not(state: CLOSED_STATES)
    closed = where(state: CLOSED_STATES).where(arel_table[:last_article_at].gteq(retention))
    openish.or(closed)
  }
  # SQL twin of #unread_for? for badge counts.
  scope :unread_for, ->(user) {
    join = sanitize_sql_array([
      "LEFT JOIN support_ticket_reads viewer_reads " \
      "ON viewer_reads.support_ticket_id = support_tickets.id AND viewer_reads.user_id = ?", user.id
    ])
    joins(join)
      .where.not(last_agent_article_at: nil)
      .where("viewer_reads.last_read_at IS NULL OR support_tickets.last_agent_article_at > viewer_reads.last_read_at")
  }

  def closed? = CLOSED_STATES.include?(state.to_s)

  def pending? = state.to_s.start_with?("pending")

  def open? = !closed? && !pending?

  def status_key
    return :closed if closed?
    return :pending if pending?

    :open
  end

  # Unread when a public agent article is newer than the viewer's cursor
  # (or they have no cursor yet). Customer-only threads stay read.
  def unread_for?(user)
    return false if user.blank?
    return false if last_agent_article_at.blank?

    cutoff = read_cursor_for(user)
    return true if cutoff.blank?

    last_agent_article_at > cutoff
  end

  private

  def read_cursor_for(user)
    if reads.loaded?
      reads.find { |row| row.user_id == user.id }&.last_read_at
    else
      reads.find_by(user_id: user.id)&.last_read_at
    end
  end
end
