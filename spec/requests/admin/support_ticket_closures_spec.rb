# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::SupportTicketClosures", type: :request do
  include_context "admin records"
  let(:peer) { create(:user, :admin, customer: customer) }
  let(:other) { create(:customer) }
  let(:other_admin) { create(:user, :admin, customer: other) }
  let(:owner) { find_or_create_platform_owner }
  let!(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }
  let(:guard_path) { admin_support_ticket_closure_path(customer.id, ticket) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
  end

  def stub_close(row)
    stub_zammad(:get, "/api/v1/tickets/#{row.zammad_ticket_id}?expand=true",
                body: { id: row.zammad_ticket_id, title: row.title, state: row.state })
    stub_zammad(:put, "/api/v1/tickets/#{row.zammad_ticket_id}?expand=true",
                body: { id: row.zammad_ticket_id, title: row.title, state: "closed" })
  end

  def expect_no_zammad_write
    expect(WebMock).not_to have_requested(:put, %r{/api/v1/tickets})
    expect(WebMock).not_to have_requested(:post, %r{/api/v1/ticket_articles})
  end

  it_behaves_like "an admin-guarded request", :post

  describe "tenant admin" do
    before { sign_in admin }

    it "closes a ticket and redirects with the closed notice" do
      stub_close(ticket)

      post admin_support_ticket_closure_path(customer.id, ticket)

      expect(ticket.reload).to be_closed
      expect(response).to redirect_to(admin_support_ticket_path(customer.id, ticket))
      expect(flash[:notice]).to eq(I18n.t("support.flash.closed"))
      expect(WebMock).to have_requested(:put, "#{zammad_url}/api/v1/tickets/#{ticket.zammad_ticket_id}?expand=true")
    end

    it "closes a colleague's ticket" do
      peer_ticket = create(:support_ticket, customer: customer, user: peer, zammad_ticket_id: 502)
      stub_close(peer_ticket)

      post admin_support_ticket_closure_path(customer.id, peer_ticket)

      expect(peer_ticket.reload).to be_closed
      expect(response).to redirect_to(admin_support_ticket_path(customer.id, peer_ticket))
    end

    it "returns 404 when closing another tenant's ticket via the acting tenant URL" do
      foreign = create(:support_ticket, customer: other, user: other_admin)
      post admin_support_ticket_closure_path(customer.id, foreign)
      expect(response).to have_http_status(:not_found)
      expect(foreign.reload).not_to be_closed
      expect_no_zammad_write
    end

    it "rejects close of another tenant's ticket on that tenant's URL" do
      foreign = create(:support_ticket, customer: other, user: other_admin)
      post admin_support_ticket_closure_path(other.id, foreign)
      expect(response).to have_http_status(:forbidden).or have_http_status(:found).or have_http_status(:not_found)
      expect(response).not_to have_http_status(:ok)
      expect(foreign.reload).not_to be_closed
    end
  end

  describe "platform owner" do
    before { sign_in owner }

    it "cannot close a tenant ticket" do
      post admin_support_ticket_closure_path(customer.id, ticket)

      expect(ticket.reload).not_to be_closed
      expect(response).to redirect_to(admin_support_ticket_path(customer.id, ticket))
      expect(flash[:alert]).to eq(I18n.t("support.errors.owner_read_only"))
      expect_no_zammad_write
    end
  end
end
