# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::SupportTickets", type: :request do
  include_context "admin records"
  let(:member) { create(:user, :member, customer: customer) }
  let(:peer) { create(:user, :admin, customer: customer) }
  let(:other) { create(:customer) }
  let(:other_admin) { create(:user, :admin, customer: other) }
  let(:owner) { find_or_create_platform_owner }
  let(:guard_path) { admin_support_tickets_path(customer.id) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
  end

  def stub_thread(ticket)
    stub_zammad(:get, "/api/v1/tickets/#{ticket.zammad_ticket_id}?expand=true",
                body: { id: ticket.zammad_ticket_id, title: ticket.title, state: ticket.state })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/#{ticket.zammad_ticket_id}?expand=true", body: [])
  end

  def stub_ticket_create(id: 501, number: "10001", title: "Stuck", state: "new")
    stub_zammad(:post, "/api/v1/tickets?expand=true", status: 201, body: {
      id: id, number: number, title: title, state: state, updated_at: Time.current.iso8601
    })
  end

  def stub_reply(ticket)
    stub_zammad(:get, "/api/v1/tickets/#{ticket.zammad_ticket_id}?expand=true",
                body: { id: ticket.zammad_ticket_id, title: ticket.title, state: ticket.state })
    stub_zammad(:post, "/api/v1/ticket_articles?expand=true", status: 201, body: {
      id: 9, ticket_id: ticket.zammad_ticket_id, sender: "Customer", body: "Any update?",
      content_type: "text/plain", internal: false, created_at: Time.current.iso8601, created_by_id: 201
    })
  end

  def expect_no_zammad_write
    expect(WebMock).not_to have_requested(:post, %r{/api/v1/tickets})
    expect(WebMock).not_to have_requested(:put, %r{/api/v1/tickets})
    expect(WebMock).not_to have_requested(:post, %r{/api/v1/ticket_articles})
  end

  def denied
    have_http_status(:forbidden).or have_http_status(:found).or have_http_status(:not_found)
  end

  it_behaves_like "an admin-guarded GET"
  it_behaves_like "an admin-guarded request", :post

  describe "GET show — auth guards" do
    let!(:ticket) { create(:support_ticket, customer: customer, user: admin) }
    let(:guard_path) { admin_support_ticket_path(customer.id, ticket) }

    it_behaves_like "an admin-guarded GET"
  end

  describe "POST messages — auth guards" do
    let!(:ticket) { create(:support_ticket, customer: customer, user: admin) }
    let(:guard_path) { admin_support_ticket_messages_path(customer.id, ticket) }

    it_behaves_like "an admin-guarded request", :post
  end

  describe "member" do
    before { sign_in member }

    it "is denied on every admin support URL without creating a ticket" do
      ticket = create(:support_ticket, customer: customer, user: admin)

      get admin_support_tickets_path(customer.id)
      expect(response).to denied
      expect(response).not_to have_http_status(:ok)

      get admin_support_ticket_path(customer.id, ticket)
      expect(response).to denied

      expect {
        post admin_support_tickets_path(customer.id),
             params: { support_ticket: { subject: "Hi", body: "There" } }
      }.not_to change(SupportTicket, :count)
      expect(response).to denied

      post admin_support_ticket_messages_path(customer.id, ticket),
           params: { support_ticket_message: { body: "More detail." } }
      expect(response).to denied

      post admin_support_ticket_closure_path(customer.id, ticket)
      expect(response).to denied

      get admin_support_ticket_attachment_path(customer.id, ticket, 9, 44)
      expect(response).to denied

      expect_no_zammad_write
    end
  end

  describe "tenant admin" do
    before { sign_in admin }

    it "lists every ticket of the customer, including a colleague's, and never another tenant's" do
      mine = create(:support_ticket, customer: customer, user: admin, title: "Mine from Ada")
      peer_ticket = create(:support_ticket, customer: customer, user: peer, title: "Opened by a colleague")
      create(:support_ticket, customer: other, user: other_admin, title: "Secret other tenant")

      get admin_support_tickets_path(customer.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(mine.title)
      expect(response.body).to include(peer_ticket.title)
      expect(response.body).not_to include("Secret other tenant")
    end

    it "shows a colleague admin's ticket" do
      ticket = create(:support_ticket, customer: customer, user: peer, title: "Colleague opened this")
      stub_thread(ticket)

      get admin_support_ticket_path(customer.id, ticket)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(ticket.title)
    end

    it "puts the status, summary, and a confirmed Close ticket action in the page header" do
      ticket = create(:support_ticket, customer: customer, user: admin, number: "10042", state: "open")
      stub_thread(ticket)

      get admin_support_ticket_path(customer.id, ticket)

      html = Nokogiri::HTML(response.body)
      header = html.at_css("h1").ancestors("div").first
      expect(header.text).to include(I18n.t("help.status.open"))
      expect(response.body).to include("#10042 · Opened")
      close = html.at_css("form[action='#{admin_support_ticket_closure_path(customer.id, ticket)}'] button[type='submit']")
      expect(close.text.strip).to eq(I18n.t("support.ui.thread.close_ticket"))
      expect(close["data-turbo-confirm"]).to eq(I18n.t("support.ui.thread.close_confirm"))
      expect(html.at_css("textarea#help-reply-body")).to be_present
      expect(html.at_css("[data-help-thread-note]")).to be_nil
    end

    it "offers no Close ticket action on a closed ticket" do
      ticket = create(:support_ticket, customer: customer, user: admin, state: "closed")
      stub_thread(ticket)

      get admin_support_ticket_path(customer.id, ticket)

      expect(response.body).not_to include(I18n.t("support.ui.thread.close_ticket"))
      expect(response.body).to include(I18n.t("support.ui.thread.closed_note"))
    end

    it "returns 404 when showing another tenant's ticket via the acting tenant URL" do
      ticket = create(:support_ticket, customer: other, user: other_admin, title: "Foreign")
      get admin_support_ticket_path(customer.id, ticket)
      expect(response).to have_http_status(:not_found)
    end

    it "rejects show of another tenant's ticket on that tenant's URL" do
      ticket = create(:support_ticket, customer: other, user: other_admin)
      get admin_support_ticket_path(other.id, ticket)
      expect(response).to denied
      expect(response).not_to have_http_status(:ok)
    end

    it "creates a ticket and redirects to show with the created notice" do
      stub_ticket_create(title: "Stuck")

      expect {
        post admin_support_tickets_path(customer.id),
             params: { support_ticket: { subject: "Stuck", body: "Cannot save a page." } }
      }.to change(SupportTicket, :count).by(1)

      row = SupportTicket.last
      expect(row).to have_attributes(
        customer_id: customer.id,
        user_id: admin.id,
        title: "Stuck",
        zammad_ticket_id: 501
      )
      expect(response).to redirect_to(admin_support_ticket_path(customer.id, row))
      expect(flash[:notice]).to eq(I18n.t("support.flash.created"))
    end

    it "redirects with unavailable and writes nothing when Zammad is unreachable" do
      stub_request(:post, "#{zammad_url}/api/v1/tickets?expand=true")
        .to_raise(Faraday::ConnectionFailed.new("Failed to open TCP connection"))

      expect {
        post admin_support_tickets_path(customer.id),
             params: { support_ticket: { subject: "Stuck", body: "Cannot save a page." } }
      }.not_to change(SupportTicket, :count)

      expect(response).to redirect_to(admin_support_tickets_path(customer.id))
      expect(flash[:alert]).to eq(I18n.t("support.errors.unavailable"))
    end

    it "redirects with unavailable and writes nothing when Zammad returns 5xx" do
      stub_zammad(:post, "/api/v1/tickets?expand=true", status: 503, body: { error: "down" })

      expect {
        post admin_support_tickets_path(customer.id),
             params: { support_ticket: { subject: "Stuck", body: "Cannot save a page." } }
      }.not_to change(SupportTicket, :count)

      expect(response).to redirect_to(admin_support_tickets_path(customer.id))
      expect(flash[:alert]).to eq(I18n.t("support.errors.unavailable"))
    end

    it "appends a reply on a colleague's ticket" do
      ticket = create(:support_ticket, customer: customer, user: peer)
      stub_reply(ticket)

      post admin_support_ticket_messages_path(customer.id, ticket),
           params: { support_ticket_message: { body: "Any update?" } }

      expect(response).to redirect_to(admin_support_ticket_path(customer.id, ticket))
      expect(flash[:notice]).to eq(I18n.t("support.flash.replied"))
      expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/ticket_articles?expand=true")
    end

    it "returns 404 when replying to another tenant's ticket via the acting tenant URL" do
      ticket = create(:support_ticket, customer: other, user: other_admin)
      post admin_support_ticket_messages_path(customer.id, ticket),
           params: { support_ticket_message: { body: "Hijack" } }
      expect(response).to have_http_status(:not_found)
      expect_no_zammad_write
    end
  end

  describe "platform owner" do
    before { sign_in owner }

    it "can view the tenant index and a tenant ticket" do
      ticket = create(:support_ticket, customer: customer, user: admin, title: "Tenant ticket")
      stub_thread(ticket)

      get admin_support_tickets_path(customer.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(ticket.title)

      get admin_support_ticket_path(customer.id, ticket)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(ticket.title)
    end

    it "sees why the ticket is read-only and no reply or close controls" do
      ticket = create(:support_ticket, customer: customer, user: admin, state: "open")
      stub_thread(ticket)

      get admin_support_ticket_path(customer.id, ticket)

      html = Nokogiri::HTML(response.body)
      expect(html.at_css("[data-help-thread-note]").text).to include(I18n.t("support.errors.owner_read_only"))
      expect(html.at_css("textarea#help-reply-body")).to be_nil
      expect(html.at_css("form[action='#{admin_support_ticket_closure_path(customer.id, ticket)}']")).to be_nil
    end

    it "cannot create a ticket" do
      expect {
        post admin_support_tickets_path(customer.id),
             params: { support_ticket: { subject: "Hi", body: "There" } }
      }.not_to change(SupportTicket, :count)

      expect(response).to redirect_to(admin_support_tickets_path(customer.id))
      expect(flash[:alert]).to eq(I18n.t("support.errors.owner_read_only"))
      expect_no_zammad_write
    end

    it "cannot reply" do
      ticket = create(:support_ticket, customer: customer, user: admin)
      post admin_support_ticket_messages_path(customer.id, ticket),
           params: { support_ticket_message: { body: "Owner should not write." } }

      expect(response).to redirect_to(admin_support_ticket_path(customer.id, ticket))
      expect(flash[:alert]).to eq(I18n.t("support.errors.owner_read_only"))
      expect_no_zammad_write
    end
  end
end
