# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::HandleWebhook do
  let(:secret) { "webhook-secret" }
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let!(:ticket) do
    create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501,
           title: "Old", state: "new", last_article_at: 1.day.ago,
           zammad_updated_at: 1.hour.ago)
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

  it "rejects an invalid signature as unauthorized" do
    body = payload
    result = described_class.call(raw_body: body, signature: "sha1=deadbeef")
    expect(result).not_to be_success
    expect(result.errors[:base]).to include(:unauthorized)
    expect(ticket.reload.title).to eq("Old")
  end

  it "updates the matching index row" do
    body = payload
    result = described_class.call(raw_body: body, signature: signed(body))

    expect(result).to be_success
    ticket.reload
    expect(ticket.title).to eq("Updated")
    expect(ticket.state).to eq("open")
    expect(ticket.number).to eq("10001")
  end

  it "no-ops unknown Zammad ticket ids" do
    ghost = {
      "ticket" => { "id" => 999, "number" => "9", "title" => "Ghost", "state" => "open", "updated_at" => Time.current.iso8601 }
    }.to_json
    result = described_class.call(raw_body: ghost, signature: signed(ghost))
    expect(result).to be_success
    expect(ticket.reload.title).to eq("Old")
    expect(Notifications::Stream).not_to have_received(:broadcast_help!)
  end

  it "bumps last_agent_article_at and broadcasts only for public Agent articles" do
    created = 2.minutes.from_now.change(usec: 0)
    article = {
      "id" => 12, "sender" => "Agent", "internal" => false, "created_at" => created.iso8601,
      "body" => "Looking into this.", "content_type" => "text/plain"
    }
    body = payload(article: article)
    result = described_class.call(raw_body: body, signature: signed(body))

    expect(result).to be_success
    expect(ticket.reload.last_agent_article_at).to be_within(1.second).of(created)
    expect(Notifications::Stream).to have_received(:broadcast_help!).with(
      ticket: ticket, article: kind_of(Support::Zammad::Article)
    )
  end

  it "does not bump last_agent_article_at for customer or internal articles" do
    customer_body = payload(article: { "id" => 1, "sender" => "Customer", "internal" => false, "created_at" => Time.current.iso8601 })
    described_class.call(raw_body: customer_body, signature: signed(customer_body))
    expect(ticket.reload.last_agent_article_at).to be_nil

    internal = payload(article: { "id" => 2, "sender" => "Agent", "internal" => true, "created_at" => Time.current.iso8601 })
    described_class.call(raw_body: internal, signature: signed(internal))
    expect(ticket.reload.last_agent_article_at).to be_nil
    expect(Notifications::Stream).not_to have_received(:broadcast_help!)
  end

  it "does not regress state or unread from an older replayed event" do
    stored_agent_at = 30.minutes.ago
    stored_updated = Time.current
    ticket.update!(
      state: "open",
      title: "Current",
      zammad_updated_at: stored_updated,
      last_article_at: stored_updated,
      last_agent_article_at: stored_agent_at
    )
    older = 2.hours.ago
    body = payload(
      article: { "id" => 3, "sender" => "Agent", "internal" => false, "created_at" => older.iso8601 },
      title: "Stale", state: "closed", updated_at: older.iso8601
    )
    described_class.call(raw_body: body, signature: signed(body))

    ticket.reload
    expect(ticket.state).to eq("open")
    expect(ticket.title).to eq("Current")
    expect(ticket.zammad_updated_at).to be_within(1.second).of(stored_updated)
    expect(ticket.last_article_at).to be_within(1.second).of(stored_updated)
    expect(ticket.last_agent_article_at).to be_within(1.second).of(stored_agent_at)
  end

  it "indexes an unknown ticket when customer and organization mappings match" do
    mapping = create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    ghost = {
      "ticket" => {
        "id" => 999, "number" => "10099", "title" => "Backfill", "state" => "open",
        "customer_id" => mapping.zammad_user_id, "organization_id" => 15,
        "updated_at" => Time.current.iso8601
      }
    }.to_json

    expect {
      result = described_class.call(raw_body: ghost, signature: signed(ghost))
      expect(result).to be_success
    }.to change(SupportTicket, :count).by(1)

    row = SupportTicket.find_by!(zammad_ticket_id: 999)
    expect(row.customer_id).to eq(customer.id)
    expect(row.user_id).to eq(admin.id)
    expect(row.title).to eq("Backfill")
  end

  it "ignores an unknown ticket whose organization does not match the mapped customer" do
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    ghost = {
      "ticket" => {
        "id" => 999, "number" => "10099", "title" => "Wrong org", "state" => "open",
        "customer_id" => 201, "organization_id" => 99,
        "updated_at" => Time.current.iso8601
      }
    }.to_json

    expect {
      result = described_class.call(raw_body: ghost, signature: signed(ghost))
      expect(result).to be_success
    }.not_to change(SupportTicket, :count)
  end

  it "returns ok for invalid JSON, a non-object body, or a non-hash ticket/article" do
    ["not-json", "[1]", "true", { "ticket" => "nope" }.to_json].each do |body|
      result = described_class.call(raw_body: body, signature: signed(body))
      expect(result).to be_success
    end
    body = { "ticket" => { "id" => 501, "title" => "Updated", "state" => "open", "number" => "10001", "updated_at" => Time.current.iso8601 }, "article" => [ 1 ] }.to_json
    result = described_class.call(raw_body: body, signature: signed(body))
    expect(result).to be_success
    expect(ticket.reload.title).to eq("Updated")
  end
end
