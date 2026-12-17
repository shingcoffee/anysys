# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpMessageBubbleComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:created_at) { Time.zone.parse("2026-03-01 12:00:00") }
  let(:viewer) { double("User", id: 5) }
  let(:ticket) do
    Struct.new(:id, :customer_id, keyword_init: true) do
      def to_param = id.to_s
    end.new(id: 2, customer_id: 12_345_678)
  end
  let(:viewer_zammad_user_id) { 7 }

  def article_class
    @article_class ||= Data.define(
      :id, :ticket_id, :sender, :from, :created_by_id, :body, :content_type,
      :internal, :created_at, :attachments
    ) do
      def agent? = sender == "Agent"
      def html? = content_type == "text/html"
    end
  end

  def attachment_class
    @attachment_class ||= Data.define(:id, :article_id, :filename, :size, :content_type)
  end

  def build_article(**overrides)
    article_class.new(
      **{
        id: 1,
        ticket_id: 10,
        sender: "Customer",
        from: "Ada Admin",
        created_by_id: 7,
        body: "Need help with this screen.",
        content_type: "text/plain",
        internal: false,
        created_at: created_at,
        attachments: []
      }.merge(overrides)
    )
  end

  def render_bubble(article, **overrides)
    render_inline(
      described_class.new(
        article: article,
        viewer: viewer,
        viewer_zammad_user_id: viewer_zammad_user_id,
        ticket: ticket,
        **overrides
      )
    )
  end

  it "shows a colleague message with an initials avatar, author, and timestamp" do
    article = build_article(created_by_id: 8, from: "Bob Colleague", body: "Need help with this screen.")
    render_bubble(article)

    expect(page).to have_css("article[data-side='theirs'][data-sender='customer']")
    expect(page).to have_text("Need help with this screen.")
    expect(page).to have_css("span[aria-hidden='true']", text: "BC")
    expect(page).to have_css("p", text: "Bob Colleague")
    expect(page).not_to have_text(I18n.t("chrome.help_menu.thread.you"))
    expect(page).to have_css("time[datetime='#{created_at.iso8601}']")
    expect(page).to have_text(I18n.l(created_at, format: :short))
  end

  it "drops the email address from a display-name sender" do
    render_bubble(build_article(created_by_id: 8, from: '"Bob Colleague" <bob@example.com>'))

    expect(page).to have_css("p", text: "Bob Colleague")
    expect(page).not_to have_text("bob@example.com")
  end

  it "keeps a bare email address as the author" do
    render_bubble(build_article(created_by_id: 8, from: "bob@example.com"))

    expect(page).to have_css("p", text: "bob@example.com")
  end

  it "falls back to the colleague label when from is blank" do
    render_bubble(build_article(created_by_id: 8, from: nil))

    expect(page).to have_text(I18n.t("support.ui.thread.colleague"))
  end

  it "tags the viewer's own message with their name and a You badge" do
    render_bubble(build_article(from: "Ada Admin <ada@example.com>"))

    expect(page).to have_css("article[data-side='mine']")
    expect(page).to have_css("p", text: "Ada Admin")
    expect(page).to have_css(".badge", text: "You")
    expect(page).to have_css("time[datetime]")
  end

  it "labels the viewer's own message You when the sender has no name" do
    render_bubble(build_article(from: ""))

    expect(page).to have_css("article[data-side='mine']")
    expect(page).to have_css("p", text: "You")
    expect(page).not_to have_css(".badge")
  end

  it "labels an agent article as the support team with a tinted card" do
    article = build_article(sender: "Agent", created_by_id: 99, from: "Agent Name", body: "Looking into it.")
    render_bubble(article)

    expect(page).to have_css("article[data-side='theirs'][data-sender='agent']")
    expect(page).to have_text("Looking into it.")
    expect(page).to have_css("p", text: I18n.t("support.ui.thread.support_team"))
    expect(page).to have_css("div.bg-accent-subtle\\/60", text: "Looking into it.")
    expect(page).to have_css("span.bg-accent svg")
    expect(page).not_to have_text("Agent Name")
  end

  it "strips script tags from HTML bodies and keeps the surrounding text" do
    article = build_article(
      sender: "Agent",
      created_by_id: 99,
      content_type: "text/html",
      body: '<script>alert(1)</script><p>Safe body</p>'
    )
    render_bubble(article)

    expect(page).not_to have_css("script")
    expect(page.native.to_html).not_to include("<script")
    expect(page).to have_text("Safe body")
  end

  it "formats plain text with line breaks" do
    render_bubble(build_article(body: "Line one\n\nLine two"))

    expect(page).to have_css("p", text: "Line one")
    expect(page).to have_css("p", text: "Line two")
  end

  it "previews image attachments as thumbnails that open in a new tab" do
    attachment = attachment_class.new(
      id: 9, article_id: 1, filename: "shot.png", size: 1200, content_type: "image/png"
    )
    render_bubble(build_article(attachments: [attachment]))

    path = admin_support_ticket_attachment_path(ticket.customer_id, ticket, 1, 9)
    expect(page).to have_text(I18n.t("support.ui.thread.attachments"))
    expect(page).to have_link("shot.png", href: path)
    expect(page).to have_css("a[href='#{path}'][target='_blank'][rel='noopener'] img[src='#{path}'][alt='shot.png'][loading='lazy']")
  end

  it "shows other attachments as file chips with their size" do
    attachment = attachment_class.new(
      id: 10, article_id: 1, filename: "log.txt", size: 2048, content_type: "text/plain"
    )
    render_bubble(build_article(attachments: [attachment]))

    path = admin_support_ticket_attachment_path(ticket.customer_id, ticket, 1, 10)
    expect(page).to have_link("log.txt", href: path)
    expect(page).not_to have_css("img")
    expect(page).to have_text("2 KB")
  end

  it "omits the size when it is unknown" do
    attachment = attachment_class.new(
      id: 10, article_id: 1, filename: "log.txt", size: nil, content_type: "text/plain"
    )
    render_bubble(build_article(attachments: [attachment]))

    expect(page).to have_link("log.txt")
    expect(page).not_to have_text("Bytes")
  end

  it "renders attachments as plain text without a ticket to link through" do
    attachment = attachment_class.new(
      id: 9, article_id: 1, filename: "shot.png", size: 1200, content_type: "image/png"
    )
    render_bubble(build_article(attachments: [attachment]), ticket: nil)

    expect(page).to have_text("shot.png")
    expect(page).not_to have_link("shot.png")
    expect(page).not_to have_css("img")
  end
end
