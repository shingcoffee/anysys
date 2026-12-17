# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpThreadComponent, type: :component do
  let(:created_at) { Time.zone.parse("2026-03-01 11:00:00") }
  let(:article_at) { Time.zone.parse("2026-03-01 12:00:00") }
  let(:viewer) { double("User", id: 5, platform_owner?: false) }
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
          reply_path: "/42/admin/support_tickets/2/messages",
          close_path: "/42/admin/support_tickets/2/closure"
        }.merge(overrides)
      )
    )
  end

  it "renders the ticket number, title, thread, and a reply composer when open" do
    render_thread

    expect(page).to have_text("#10001")
    expect(page).to have_text("Need help with this screen.")
    expect(page).to have_css("article[data-side='mine'].items-end")
    expect(page).to have_text("You")
    expect(page).to have_text("Conversation")
    expect(page).to have_css("[data-help-region='chat']")
    expect(page).to have_css("[data-help-region='details']")
    expect(page).to have_text(I18n.t("help.status.open"))
    expect(page).not_to have_link(I18n.t("maint_platform.customers.index.act_as"))
    expect(page).not_to have_button("Mark resolved")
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
    expect(page).to have_button(I18n.t("common.actions.close"))
    expect(page).to have_css("form[action='/42/admin/support_tickets/2/closure'][data-turbo-confirm]")
  end

  it "hides the composer and close action on a closed ticket" do
    render_thread(ticket: build_ticket(closed?: true, status_key: :closed))

    expect(page).to have_text(I18n.t("support.ui.thread.closed_note"))
    expect(page).to have_text(I18n.t("common.status.closed"))
    expect(page).not_to have_css("button[aria-label='#{I18n.t("chrome.help_menu.thread.send_reply")}']")
    expect(page).not_to have_button(I18n.t("common.actions.close"))
    expect(page).not_to have_css("textarea#help-reply-body")
  end

  it "hides reply and close forms when paths are nil" do
    render_thread(reply_path: nil, close_path: nil)

    expect(page).not_to have_css("button[aria-label='#{I18n.t("chrome.help_menu.thread.send_reply")}']")
    expect(page).not_to have_button(I18n.t("common.actions.close"))
    expect(page).not_to have_css("form[data-help-thread-target='form']")
    expect(page).not_to have_text(I18n.t("support.ui.thread.closed_note"))
    expect(page).to have_css("[data-controller='help-thread']")
    expect(page).to have_css("[data-help-thread-target='thread']")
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
