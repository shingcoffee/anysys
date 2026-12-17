# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Zammad::Connection do
  it "raises NotConfigured when settings are incomplete" do
    Support::ZammadSettings.delete_all
    expect { described_class.open { |_c| } }.to raise_error(Support::Zammad::NotConfigured)
  end

  it "sends Token authorization and the From header on behalf of a user" do
    configure_zammad!
    stub_zammad(:get, "/api/v1/tickets/9?expand=true", body: { id: 9, title: "T", state: "open" })

    described_class.open(on_behalf_of: 201) { |client| client.ticket.find(9) }

    expect(WebMock).to have_requested(:get, "#{zammad_url}/api/v1/tickets/9?expand=true").with { |req|
      req.headers["Authorization"].to_s.start_with?("Token ") &&
        req.headers["Authorization"].include?(zammad_token) &&
        req.headers["From"].to_s == "201"
    }
  end

  it "normalises Faraday errors" do
    configure_zammad!
    stub_request(:get, "#{zammad_url}/api/v1/tickets/9?expand=true").to_timeout

    expect {
      described_class.open { |client| client.ticket.find(9) }
    }.to raise_error(Support::Zammad::Error)
  end
end
