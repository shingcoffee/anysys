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

  it "aligns a colleague message to the left with a visible author and timestamp" do
    article = build_article(created_by_id: 8, from: "Bob Colleague", body: "Need help with this screen.")
    render_bubble(article)

    expect(page).to have_text("Need help with this screen.")
    expect(page).to have_css("article[data-side='theirs'].items-start")
    expect(page).to have_text("Bob Colleague")
    expect(page).to have_css("time[datetime='#{created_at.iso8601}']")
    expect(page).to have_text(I18n.l(created_at, format: :short))
  end

  it "falls back to the colleague label when from is blank" do
    render_bubble(build_article(created_by_id: 8, from: nil))

    expect(page).to have_text(I18n.t("support.ui.thread.colleague"))
  end

  it "aligns the viewer's own message to the right with a visible You label" do
    render_bubble(build_article)

    expect(page).to have_css("article[data-side='mine'].items-end")
    expect(page).to have_text("You")
    expect(page).to have_css("time[datetime]")
  end

  it "labels an agent article as the support team" do
    article = build_article(sender: "Agent", created_by_id: 99, from: "Agent Name", body: "Looking into it.")
    render_bubble(article)

    expect(page).to have_css("article[data-side='theirs']")
    expect(page).to have_text("Looking into it.")
    expect(page).to have_text(I18n.t("support.ui.thread.support_team"))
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

  it "links attachments through the ticket attachment path" do
    attachment = attachment_class.new(
      id: 9, article_id: 1, filename: "shot.png", size: 1200, content_type: "image/png"
    )
    render_bubble(build_article(attachments: [attachment]))

    expect(page).to have_link(
      "shot.png",
      href: admin_support_ticket_attachment_path(ticket.customer_id, ticket, 1, 9)
    )
  end
end
