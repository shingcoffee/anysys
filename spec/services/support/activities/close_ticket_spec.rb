# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::CloseTicket do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
    allow(Notifications::Stream).to receive(:broadcast_help!)
  end

  it "sets the Zammad state to closed and updates the index row" do
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:put, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "closed" })

    result = described_class.call(ticket: ticket, user: admin)

    expect(result).to be_success
    expect(ticket.reload).to be_closed
    expect(WebMock).to have_requested(:put, "#{zammad_url}/api/v1/tickets/501?expand=true").with { |req|
      json = JSON.parse(req.body)
      req.headers["From"].to_s == "201" && json["state"] == "closed"
    }
  end

  it "refuses an already closed ticket" do
    ticket.update!(state: "closed")
    result = described_class.call(ticket: ticket, user: admin)
    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.ticket_closed"))
  end
end
