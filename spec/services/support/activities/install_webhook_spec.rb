# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::InstallWebhook do
  it "creates a webhook and trigger and stores their ids" do
    settings = configure_zammad!(zammad_webhook_id: nil, zammad_trigger_id: nil, webhook_secret: nil)
    stub_zammad(:post, "/api/v1/webhooks?expand=true", status: 201, body: { id: 11, name: "Anysys support" })
    stub_zammad(:post, "/api/v1/triggers?expand=true", status: 201, body: { id: 22, name: "Anysys support index" })

    result = described_class.call
    expect(result).to be_success
    settings.reload
    expect(settings.zammad_webhook_id).to eq(11)
    expect(settings.zammad_trigger_id).to eq(22)
    expect(settings.webhook_secret).to be_present

    expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/webhooks?expand=true").with { |req|
      json = JSON.parse(req.body)
      json["endpoint"] == "https://app.example/support/webhooks/zammad" &&
        json["ssl_verify"] == true &&
        json["signature_token"] == settings.webhook_secret
    }
    expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/triggers?expand=true").with { |req|
      json = JSON.parse(req.body)
      json.dig("condition", "ticket.action", "value") == "update" &&
        json.dig("perform", "notification.webhook", "webhook_id") == 11
    }
  end

  it "updates existing webhook and trigger ids" do
    configure_zammad!(zammad_webhook_id: 11, zammad_trigger_id: 22, webhook_secret: "keep")
    stub_zammad(:get, "/api/v1/webhooks/11?expand=true", body: { id: 11, name: "Anysys support" })
    stub_zammad(:put, "/api/v1/webhooks/11?expand=true", body: { id: 11 })
    stub_zammad(:get, "/api/v1/triggers/22?expand=true", body: { id: 22, name: "Anysys support index" })
    stub_zammad(:put, "/api/v1/triggers/22?expand=true", body: { id: 22 })

    expect(described_class.call).to be_success
    expect(WebMock).to have_requested(:put, "#{zammad_url}/api/v1/webhooks/11?expand=true")
    expect(WebMock).to have_requested(:put, "#{zammad_url}/api/v1/triggers/22?expand=true")
  end

  it "requires a callback base URL" do
    configure_zammad!(callback_base_url: "")
    result = described_class.call
    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.callback_url_missing"))
  end
end
