# frozen_string_literal: true

class HelpMessageBubbleComponent < ApplicationComponent
  def initialize(article:, viewer:, viewer_zammad_user_id: nil, ticket: nil)
    @article = article
    @viewer = viewer
    @viewer_zammad_user_id = viewer_zammad_user_id
    @ticket = ticket
  end

  attr_reader :article, :viewer, :viewer_zammad_user_id, :ticket

  def mine?
    viewer_zammad_user_id.present? && article.created_by_id == viewer_zammad_user_id
  end

  def author_label
    if mine?
      I18n.t("chrome.help_menu.thread.you")
    elsif article.agent?
      I18n.t("support.ui.thread.support_team")
    else
      article.from.presence || I18n.t("support.ui.thread.colleague")
    end
  end

  def article_classes
    alignment = mine? ? "items-end" : "items-start"
    "flex flex-col gap-1 #{alignment}"
  end

  def bubble_classes
    if mine?
      "w-fit max-w-[min(85%,28rem)] rounded-2xl rounded-br-md bg-accent px-3.5 py-2 text-sm leading-6 text-white"
    else
      "w-fit max-w-[min(85%,28rem)] rounded-2xl rounded-bl-md bg-canvas px-3.5 py-2 text-sm leading-6 text-text-primary ring-1 ring-border-subtle"
    end
  end

  def timestamp_label
    I18n.l(article.created_at, format: :short)
  end

  def attachments
    Array(article.attachments)
  end

  def attachment_path(attachment)
    return if ticket.blank?

    helpers.admin_support_ticket_attachment_path(
      ticket.customer_id, ticket, attachment.article_id, attachment.id
    )
  end
end
