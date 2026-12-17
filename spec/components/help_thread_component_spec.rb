# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpThreadComponent, type: :component do
  let(:created_at) { Time.zone.parse("2026-03-01 11:00:00") }
  let(:article_at) { Time.zone.parse("2026-03-01 12:00:00") }
  let(:viewer) { double("User", id: 5, platform_owner?: false) }
  let(:opener) { double("User", display_name: "Ada Lovelace") }
  let(:ticket) { build_ticket }
  let(:articles) { [build_article] }

  def article_class
    @article_class ||= Data.define(
      :id, :ticket_id, :sender, :from, :created_by_id, :body, :content_type,
      :internal, :created_at, :attachments
    ) do
      def agent? = sender == "Agent"
      def html? = content_type == "text/html"
    end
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
        created_at: article_at,
        attachments: []
      }.merge(overrides)
    )
  end

  def build_ticket(**overrides)
    double(
      "SupportTicket",
      **{
        id: 2,
        customer_id: 42,
        number: "10001",
        title: "Need help with this screen.",
        status_key: :open,
        closed?: false,
        user: opener,
        created_at: created_at,
        last_article_at: article_at
      }.merge(overrides)
    )
  end

  def render_thread(**overrides)
    render_inline(
      described_class.new(
        **{
          ticket: ticket,
          articles: articles,
          viewer: viewer,
          viewer_zammad_user_id: 7,
          thread_error: nil,
          reply_path: "/42/admin/support_tickets/2/messages"
        }.merge(overrides)
      )
    )
  end

  it "renders the conversation, the details panel, and a reply composer when open" do
    render_thread

    chat = page.find("section[data-help-region='chat']")
    expect(chat).to have_css("h2#support-ticket-conversation", text: "Conversation")
    expect(chat).to have_text("1 message")
    expect(chat).to have_css("article[data-side='mine']", text: "Need help with this screen.")
    expect(chat).to have_text("You")
    expect(page).to have_css("button[aria-label='#{I18n.t("chrome.help_menu.thread.send_reply")}']")
    expect(page).to have_css("form[action='/42/admin/support_tickets/2/messages']")
    expect(page).to have_css("form[data-controller='help-attachments']")
    expect(page).to have_css("form[data-help-thread-target='form']")
    expect(page).to have_css("input#help-reply-files")
    expect(page).to have_css("textarea#help-reply-body[name='support_ticket_message[body]']")
    expect(page).to have_css("[data-help-thread-target='thread'].overflow-y-auto")
    expect(page).to have_css("[data-controller='help-thread']")
    expect(page).to have_css("#support-ticket-messages-2")
    expect(page).to have_text(I18n.t("chrome.help_menu.thread.send_hint"))
    expect(page).not_to have_css("[data-help-thread-note]")
  end

  it "lists the ticket details in the sidebar, which leads on mobile" do
    render_thread

    details = page.find("aside[data-help-region='details'][aria-labelledby='support-ticket-details']")
    expect(details[:class]).to include("order-first", "lg:order-none", "lg:sticky")
    expect(details).to have_css("h2", text: I18n.t("support.ui.thread.details"))
    expect(details).to have_text(I18n.t("help.status.open"))
    expect(details).to have_text("#10001")
    expect(details).to have_text(I18n.t("support.ui.thread.opened_by"))
    expect(details).to have_text("Ada Lovelace")
    expect(details).to have_text(I18n.l(created_at, format: :short))
    expect(details).to have_text(I18n.l(article_at, format: :short))
  end

  it "omits the opener row when the ticket has no user" do
    render_thread(ticket: build_ticket(user: nil))

    expect(page).not_to have_text(I18n.t("support.ui.thread.opened_by"))
  end

  it "does not render a close action inside the thread" do
    render_thread

    expect(page).not_to have_button(I18n.t("support.ui.thread.close_ticket"))
    expect(page).not_to have_button(I18n.t("common.actions.close"))
  end

  it "replaces the composer with the closed note on a closed ticket" do
    render_thread(ticket: build_ticket(closed?: true, status_key: :closed),
                  read_only_note: I18n.t("support.errors.owner_read_only"))

    expect(page).to have_css("[data-help-thread-note]", text: I18n.t("support.ui.thread.closed_note"))
    expect(page).not_to have_text(I18n.t("support.errors.owner_read_only"))
    expect(page).to have_text(I18n.t("common.status.closed"))
    expect(page).not_to have_css("button[aria-label='#{I18n.t("chrome.help_menu.thread.send_reply")}']")
    expect(page).not_to have_css("textarea#help-reply-body")
  end

  it "explains why an open ticket is read-only when a note is given" do
    render_thread(reply_path: nil, read_only_note: I18n.t("support.errors.owner_read_only"))

    expect(page).to have_css("[data-help-thread-note]", text: I18n.t("support.errors.owner_read_only"))
    expect(page).not_to have_css("form[data-help-thread-target='form']")
  end

  it "renders neither composer nor note when the reply path is nil without a note" do
    render_thread(reply_path: nil)

    expect(page).not_to have_css("button[aria-label='#{I18n.t("chrome.help_menu.thread.send_reply")}']")
    expect(page).not_to have_css("form[data-help-thread-target='form']")
    expect(page).not_to have_css("[data-help-thread-note]")
    expect(page).to have_css("[data-controller='help-thread']")
    expect(page).to have_css("[data-help-thread-target='thread']")
  end

  it "ignores the read-only note while the viewer can reply" do
    render_thread(read_only_note: "Should not show")

    expect(page).to have_css("textarea#help-reply-body")
    expect(page).not_to have_text("Should not show")
  end

  it "shows a non-blocking error panel without hiding the composer" do
    render_thread(thread_error: I18n.t("support.ui.thread.load_error"))

    expect(page).to have_css("[role='status'][aria-live='polite']", text: I18n.t("support.ui.thread.load_error"))
    expect(page).to have_css("textarea#help-reply-body")
    expect(page).to have_text("Need help with this screen.")
  end

  it "keeps the messages turbo target id stable" do
    expect(described_class.messages_dom_id(9)).to eq("support-ticket-messages-9")
  end
end
