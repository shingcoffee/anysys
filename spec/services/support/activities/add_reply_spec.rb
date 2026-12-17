# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::AddReply do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
    allow(Notifications::Stream).to receive(:broadcast_help!)
  end

  it "posts a customer web article on behalf of the admin" do
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:post, "/api/v1/ticket_articles?expand=true", status: 201, body: {
      id: 9, ticket_id: 501, sender: "Customer", body: "Any update?", content_type: "text/plain",
      internal: false, created_at: Time.current.iso8601, created_by_id: 201
    })

    result = described_class.call(ticket: ticket, user: admin, params: { body: "Any update?" })

    expect(result).to be_success
    expect(result.model).to be_a(Support::Zammad::Article)
    expect(result.model.body).to eq("Any update?")
    expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/ticket_articles?expand=true").with { |req|
      json = JSON.parse(req.body)
      req.headers["From"].to_s == "201" &&
        json["type"] == "web" &&
        json["sender"] == "Customer" &&
        json["internal"] == false &&
        json["content_type"] == "text/plain" &&
        json["body"] == "Any update?"
    }
    expect(Notifications::Stream).to have_received(:broadcast_help!).with(ticket: ticket, article: kind_of(Support::Zammad::Article))
  end

  it "refuses replies on a closed ticket without calling Zammad" do
    ticket.update!(state: "closed")
    result = described_class.call(ticket: ticket, user: admin, params: { body: "Too late." })

    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.ticket_closed"))
    expect(WebMock).not_to have_requested(:post, %r{/api/v1/ticket_articles})
  end
end
