# frozen_string_literal: true

class HelpThreadComponent < ApplicationComponent
  def self.messages_dom_id(ticket_id)
    "support-ticket-messages-#{ticket_id}"
  end

  def initialize(ticket:, articles:, viewer:, viewer_zammad_user_id: nil, thread_error: nil,
                 reply_path: nil, close_path: nil)
    @ticket = ticket
    @articles = Array(articles)
    @viewer = viewer
    @viewer_zammad_user_id = viewer_zammad_user_id
    @thread_error = thread_error
    @reply_path = reply_path
    @close_path = close_path
  end

  attr_reader :ticket, :articles, :viewer, :viewer_zammad_user_id, :thread_error,
              :reply_path, :close_path

  def can_reply? = reply_path.present? && !ticket.closed?

  def can_close? = close_path.present? && !ticket.closed?

  def thread_error? = thread_error.present?

  def messages_dom_id
    self.class.messages_dom_id(ticket.id)
  end

  def reply_stimulus_data
    Help::AttachmentRules.stimulus_data(accept: Help::AttachmentRules.image_accept)
  end

  def created_label
    I18n.l(ticket.created_at, format: :short)
  end

  def last_article_label
    stamp = ticket.last_article_at || ticket.created_at
    I18n.l(stamp, format: :short)
  end

  def messages_count_label
    @messages_count_label ||= I18n.t("chrome.help_menu.thread.messages_count", count: articles.size)
  end

  def number_label
    I18n.t("support.ui.thread.number", number: ticket.number)
  end
end
