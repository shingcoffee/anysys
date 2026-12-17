# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::UpdateSettings do
  before { Support::ZammadSettings.delete_all }

  it "saves connection fields and keeps a blank api_token" do
    existing = create(:support_zammad_settings, api_token: "keep-me")
    result = described_class.call(params: {
      base_url: "http://zammad.test",
      callback_base_url: "https://app.example",
      group_name: "Users",
      api_token: ""
    })

    expect(result).to be_success
    expect(existing.reload.api_token).to eq("keep-me")
    expect(existing.base_url).to eq("http://zammad.test")
  end

  it "rejects a non-http base_url" do
    result = described_class.call(params: { base_url: "ftp://x", group_name: "Users" })
    expect(result).not_to be_success
    expect(result.errors).to have_key(:base_url)
  end
end
