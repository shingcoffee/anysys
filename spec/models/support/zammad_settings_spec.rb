# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::ZammadSettings, type: :model do
  describe ".instance" do
    it "creates the singleton row when none exists" do
      described_class.delete_all
      row = described_class.instance
      expect(row).to be_persisted
      expect(row.group_name).to eq("Users")
      expect(described_class.instance).to eq(row)
    end
  end

  describe "#configured?" do
    it "requires base_url and api_token" do
      settings = build(:support_zammad_settings, base_url: "http://zammad.test", api_token: "tok")
      expect(settings).to be_configured
      settings.api_token = nil
      expect(settings).not_to be_configured
    end
  end

  describe "#webhook_url" do
    it "joins the callback base with the public webhook path" do
      settings = build(:support_zammad_settings, callback_base_url: "https://app.example/")
      expect(settings.webhook_url).to eq("https://app.example/support/webhooks/zammad")
    end

    it "is nil when the callback base is blank" do
      settings = build(:support_zammad_settings, callback_base_url: "")
      expect(settings.webhook_url).to be_nil
    end
  end

  it "reports webhook installation and token presence" do
    settings = build(:support_zammad_settings, api_token: "tok", zammad_webhook_id: 1, zammad_trigger_id: 2)
    expect(settings).to be_webhook_installed
    expect(settings).to be_api_token_present
  end
end
