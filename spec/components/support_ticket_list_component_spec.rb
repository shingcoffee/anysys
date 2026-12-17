# frozen_string_literal: true

require "rails_helper"

RSpec.describe SupportTicketListComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:customer_id) { 12_345_678 }
  let(:admin) { double("User", id: 5, platform_owner?: false, admin?: true) }
  let(:owner) { double("User", id: 1, platform_owner?: true, admin?: false) }
  let(:created_at) { Time.zone.parse("2026-03-01 11:00:00") }
  let(:last_article_at) { Time.zone.parse("2026-03-01 12:00:00") }

  TicketStub = Struct.new(
    :id, :customer_id, :number, :title, :status_key, :created_at, :last_article_at,
    :closed, :unread, keyword_init: true
  ) do
    def closed? = closed
    def unread_for?(_user) = unread
    def to_param = id.to_s
  end

  def build_ticket(**overrides)
    TicketStub.new(
      **{
        id: 2,
        customer_id: customer_id,
        number: "10001",
        title: "Need help with this screen.",
        status_key: :open,
        closed: false,
        unread: false,
        created_at: created_at,
        last_article_at: last_article_at
      }.merge(overrides)
    )
  end

  before { create(:support_zammad_settings) }

  def render_list(tickets:, viewer: admin)
    render_inline(
      described_class.new(tickets: tickets, viewer: viewer, customer_id: customer_id)
    )
  end

  it "renders a responsive list with number, title, status, last update, and unread dot" do
    ticket = build_ticket(unread: true)
    render_list(tickets: [ticket])

    expect(page).to have_text("#10001")
    expect(page).to have_text("Need help with this screen.")
    expect(page).to have_text(I18n.t("help.status.open"))
    expect(page).to have_text(I18n.l(last_article_at, format: :short))
    expect(page).to have_css("[aria-label='#{I18n.t("help.unread")}']")
    expect(page).to have_link("#10001", href: admin_support_ticket_path(customer_id, ticket))
    expect(page).to have_css("table")
    expect(page).to have_css(
      "button[data-controller='help-compose-launcher'][data-action='help-compose-launcher#open']",
      text: I18n.t("support.ui.list.new")
    )
    expect(page).not_to have_css("[data-controller='help-compose']", visible: :all)
    expect(page).not_to have_css("form", visible: :all)
  end

  it "renders the empty state and a new-ticket trigger for admins" do
    render_list(tickets: [])

    expect(page).to have_text(I18n.t("support.ui.list.empty_title"))
    expect(page).to have_text(I18n.t("support.ui.list.empty_description"))
    expect(page).to have_button(I18n.t("support.ui.list.new"))
    expect(page).not_to have_css("table")
  end

  it "hides the compose trigger for the platform owner" do
    render_list(tickets: [build_ticket], viewer: owner)

    expect(page).not_to have_button(I18n.t("support.ui.list.new"))
    expect(page).to have_text("#10001")
  end

  it "hides the compose trigger while the support desk is not configured" do
    Support::ZammadSettings.delete_all
    render_list(tickets: [build_ticket])

    expect(page).not_to have_button(I18n.t("support.ui.list.new"))
    expect(page).to have_text("#10001")
  end

  it "hides the compose trigger on an empty owner list" do
    render_list(tickets: [], viewer: owner)

    expect(page).to have_text(I18n.t("support.ui.list.empty_title"))
    expect(page).not_to have_button(I18n.t("support.ui.list.new"))
  end

  it "computes unread once per ticket across the mobile and desktop lists" do
    calls = 0
    ticket = build_ticket(unread: true)
    ticket.define_singleton_method(:unread_for?) do |_user|
      calls += 1
      true
    end
    render_list(tickets: [ ticket ])

    expect(calls).to eq(1)
    expect(page).to have_css("[aria-label='#{I18n.t("help.unread")}']", count: 2)
  end

  it "renders pending and closed status badges" do
    pending = build_ticket(id: 3, number: "10002", title: "Waiting", status_key: :pending)
    closed = build_ticket(id: 4, number: "10003", title: "Done", status_key: :closed, closed: true)
    render_list(tickets: [pending, closed])

    expect(page).to have_text(I18n.t("common.status.pending"))
    expect(page).to have_text(I18n.t("common.status.closed"))
  end
end
