# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support::ZammadWebhooks", type: :request do
  let(:secret) { "webhook-secret" }
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let!(:ticket) do
    create(
      :support_ticket,
      customer: customer,
      user: admin,
      zammad_ticket_id: 501,
      title: "Old",
      state: "new",
      last_article_at: 1.day.ago
    )
  end

  before do
    configure_zammad!(webhook_secret: secret)
    allow(Notifications::Stream).to receive(:broadcast_help!)
  end

  def signed(body)
    "sha1=#{OpenSSL::HMAC.hexdigest("SHA1", secret, body)}"
  end

  def payload(article: nil, **ticket_attrs)
    {
      "ticket" => {
        "id" => 501, "number" => "10001", "title" => "Updated", "state" => "open",
        "organization_id" => 15, "updated_at" => Time.current.iso8601
      }.merge(ticket_attrs.stringify_keys),
      "article" => article
    }.compact.to_json
  end

  def post_webhook(body, signature: signed(body))
    headers = { "Content-Type" => "application/json" }
    headers["X-Hub-Signature"] = signature if signature
    post support_zammad_webhook_path, params: body, headers: headers
  end

  it "updates the matching index row on a valid signature" do
    body = payload
    post_webhook(body)

    expect(response).to have_http_status(:ok)
    ticket.reload
    expect(ticket.title).to eq("Updated")
    expect(ticket.state).to eq("open")
    expect(ticket.number).to eq("10001")
  end

  it "sets last_agent_article_at for a public Agent article" do
    created = 2.minutes.from_now.change(usec: 0)
    article = {
      "id" => 12, "sender" => "Agent", "internal" => false, "created_at" => created.iso8601,
      "body" => "Looking into this.", "content_type" => "text/plain"
    }
    post_webhook(payload(article: article))

    expect(response).to have_http_status(:ok)
    expect(ticket.reload.last_agent_article_at).to be_within(1.second).of(created)
  end

  it "rejects an invalid signature with 401 and does not change the row" do
    post_webhook(payload, signature: "sha1=deadbeef")

    expect(response).to have_http_status(:unauthorized)
    expect(ticket.reload.title).to eq("Old")
    expect(ticket.state).to eq("new")
  end

  it "rejects a missing signature with 401 and does not change the row" do
    post_webhook(payload, signature: nil)

    expect(response).to have_http_status(:unauthorized)
    expect(ticket.reload.title).to eq("Old")
  end

  it "returns 200 and no-ops an unknown Zammad ticket id" do
    ghost = {
      "ticket" => {
        "id" => 999, "number" => "9", "title" => "Ghost", "state" => "open",
        "updated_at" => Time.current.iso8601
      }
    }.to_json
    post_webhook(ghost)

    expect(response).to have_http_status(:ok)
    expect(ticket.reload.title).to eq("Old")
  end

  it "does not bump last_agent_article_at for an internal Agent article" do
    article = {
      "id" => 2, "sender" => "Agent", "internal" => true,
      "created_at" => Time.current.iso8601, "body" => "private note"
    }
    post_webhook(payload(article: article))

    expect(response).to have_http_status(:ok)
    expect(ticket.reload.last_agent_article_at).to be_nil
    expect(ticket.state).to eq("open")
  end
end
