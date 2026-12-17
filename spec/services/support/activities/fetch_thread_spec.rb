# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::FetchThread do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:owner) { find_or_create_platform_owner }
  let(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }

  before { configure_zammad! }

  def stub_articles(rows)
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/501?expand=true", body: rows)
  end

  it "returns public articles oldest first on behalf of the admin" do
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
    later = 2.minutes.from_now
    stub_articles([
      { id: 2, sender: "Agent", internal: false, body: "Second", created_at: later.iso8601, content_type: "text/plain" },
      { id: 1, sender: "Customer", internal: false, body: "First", created_at: Time.current.iso8601, content_type: "text/plain" },
      { id: 3, sender: "Agent", internal: true, body: "Secret", created_at: later.iso8601, content_type: "text/plain" }
    ])

    result = described_class.call(ticket: ticket, viewer: admin)
    expect(result).to be_success
    expect(result.model.map(&:id)).to eq([ 1, 2 ])
    expect(WebMock).to have_requested(:get, "#{zammad_url}/api/v1/ticket_articles/by_ticket/501?expand=true").with { |req|
      req.headers["From"].to_s == "201"
    }
  end

  it "uses the agent token for the platform owner and still hides internal articles" do
    stub_articles([
      { id: 1, sender: "Customer", internal: false, body: "Hi", created_at: Time.current.iso8601 },
      { id: 2, sender: "Agent", internal: true, body: "Note", created_at: Time.current.iso8601 }
    ])

    result = described_class.call(ticket: ticket, viewer: owner)
    expect(result).to be_success
    expect(result.model.map(&:id)).to eq([ 1 ])
    expect(WebMock).to have_requested(:get, "#{zammad_url}/api/v1/ticket_articles/by_ticket/501?expand=true").with { |req|
      req.headers["From"].blank?
    }
  end
end
