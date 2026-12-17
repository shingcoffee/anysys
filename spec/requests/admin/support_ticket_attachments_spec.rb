# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::SupportTicketAttachments", type: :request do
  include_context "admin records"
  let(:other) { create(:customer) }
  let(:other_admin) { create(:user, :admin, customer: other) }
  let(:owner) { find_or_create_platform_owner }
  let!(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }
  let(:guard_path) { admin_support_ticket_attachment_path(customer.id, ticket, 9, 44) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
  end

  def stub_attachment(filename:, content_type:, data:, article_id: 9, attachment_id: 44)
    stub_zammad(:get, "/api/v1/tickets/#{ticket.zammad_ticket_id}?expand=true",
                body: { id: ticket.zammad_ticket_id, title: ticket.title, state: "open" })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/#{ticket.zammad_ticket_id}?expand=true", body: [
      {
        id: article_id, ticket_id: ticket.zammad_ticket_id, sender: "Customer", internal: false, body: "see file",
        attachments: [ { id: attachment_id, filename: filename, preferences: { "Mime-Type" => content_type } } ]
      }
    ])
    stub_request(:get, "#{zammad_url}/api/v1/ticket_attachment/#{ticket.zammad_ticket_id}/#{article_id}/#{attachment_id}")
      .to_return(status: 200, body: data, headers: { "Content-Type" => content_type })
  end

  it_behaves_like "an admin-guarded GET"

  describe "tenant admin" do
    before { sign_in admin }

    it "serves an image/png inline with nosniff" do
      stub_attachment(filename: "shot.png", content_type: "image/png", data: "PNGDATA")

      get admin_support_ticket_attachment_path(customer.id, ticket, 9, 44)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.body).to eq("PNGDATA")
      expect(response.headers["Content-Disposition"]).to start_with("inline")
      expect(response.headers["Content-Disposition"]).to include("shot.png")
      expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
    end

    it "serves an application/pdf as an attachment" do
      stub_attachment(filename: "doc.pdf", content_type: "application/pdf", data: "%PDF-fake")

      get admin_support_ticket_attachment_path(customer.id, ticket, 9, 44)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/pdf")
      expect(response.headers["Content-Disposition"]).to start_with("attachment")
      expect(response.headers["Content-Disposition"]).to include("doc.pdf")
    end

    it "serves text/html as an attachment" do
      stub_attachment(filename: "note.html", content_type: "text/html", data: "<p>hi</p>")

      get admin_support_ticket_attachment_path(customer.id, ticket, 9, 44)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/html")
      expect(response.headers["Content-Disposition"]).to start_with("attachment")
      expect(response.headers["Content-Disposition"]).to include("note.html")
    end

    it "returns 404 for another tenant's ticket via the acting tenant URL" do
      foreign = create(:support_ticket, customer: other, user: other_admin)
      get admin_support_ticket_attachment_path(customer.id, foreign, 9, 44)
      expect(response).to have_http_status(:not_found)
    end

    it "rejects another tenant's attachment on that tenant's URL" do
      foreign = create(:support_ticket, customer: other, user: other_admin)
      get admin_support_ticket_attachment_path(other.id, foreign, 9, 44)
      expect(response).to have_http_status(:forbidden).or have_http_status(:found).or have_http_status(:not_found)
      expect(response).not_to have_http_status(:ok)
    end
  end

  describe "platform owner" do
    before { sign_in owner }

    it "can read a tenant attachment" do
      stub_attachment(filename: "shot.png", content_type: "image/png", data: "PNGDATA")

      get admin_support_ticket_attachment_path(customer.id, ticket, 9, 44)

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("PNGDATA")
    end
  end
end
