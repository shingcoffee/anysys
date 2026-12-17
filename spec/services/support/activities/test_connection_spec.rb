# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::TestConnection do
  it "returns the Zammad user hash when /users/me succeeds" do
    configure_zammad!
    stub_zammad(:get, "/api/v1/users/me?expand=true", body: { id: 3, email: "agent@zammad.test", firstname: "Agent" })

    result = described_class.call
    expect(result).to be_success
    expect(result.model[:id]).to eq(3)
    expect(result.model[:email]).to eq("agent@zammad.test")
    expect(WebMock).to have_requested(:get, "#{zammad_url}/api/v1/users/me?expand=true").with { |req|
      req.headers["Authorization"].include?(zammad_token)
    }
  end

  it "surfaces a connection failure message" do
    configure_zammad!
    stub_zammad(:get, "/api/v1/users/me?expand=true", status: 401, body: { error: "Invalid token" })

    result = described_class.call
    expect(result).not_to be_success
    expect(result.messages.join).to include("Invalid token")
  end

  it "fails when not configured" do
    Support::ZammadSettings.delete_all
    result = described_class.call
    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.not_configured"))
  end
end
