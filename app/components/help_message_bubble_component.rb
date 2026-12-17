# frozen_string_literal: true

# One article in the support-ticket timeline. Also rendered on its own by
# Notifications::Stream when Zammad pushes a new reply.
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

  def agent? = article.agent?

  # Agent names stay hidden: replies come from the support team as a whole.
  def author_label
    return I18n.t("support.ui.thread.support_team") if agent?

    sender_name || I18n.t(mine? ? "chrome.help_menu.thread.you" : "support.ui.thread.colleague")
  end

  def you_tag? = mine? && sender_name.present?

  def initials = EntityGlyph.monogram(author_label)

  def avatar_classes
    base = "flex size-9 shrink-0 items-center justify-center rounded-full text-xs font-semibold ring-1"
    if agent?
      "#{base} bg-accent text-white ring-accent/30"
    elsif mine?
      "#{base} bg-accent-subtle text-accent ring-accent/20"
    else
      "#{base} bg-surface-active text-text-secondary ring-border-subtle"
    end
  end

  def card_classes
    base = "mt-1.5 rounded-xl px-4 py-3 text-sm leading-6 text-text-primary ring-1"
    agent? ? "#{base} bg-accent-subtle/60 ring-accent/15" : "#{base} bg-canvas ring-border-subtle"
  end

  def timestamp_label
    I18n.l(article.created_at, format: :short)
  end

  def attachments
    Array(article.attachments)
  end

  def image?(attachment)
    Help::AttachmentRules::IMAGE_TYPES.include?(attachment.content_type.to_s)
  end

  def size_label(attachment)
    helpers.number_to_human_size(attachment.size) if attachment.size.to_i.positive?
  end

  def attachment_path(attachment)
    return if ticket.blank?

    helpers.admin_support_ticket_attachment_path(
      ticket.customer_id, ticket, attachment.article_id, attachment.id
    )
  end

  private

  # "Ada Admin <ada@example.com>" → "Ada Admin"; a bare address is kept.
  def sender_name
    return @sender_name if defined?(@sender_name)

    raw = article.from.to_s.strip
    name = raw.sub(/\s*<[^>]*>\z/, "").delete('"').strip
    @sender_name = name.presence || raw.presence
  end
end
