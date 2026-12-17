# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::CreateTicket do
  let(:customer) { create(:customer, name: "Acme") }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:owner) { find_or_create_platform_owner }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
  end

  def stub_ticket_create(id: 501, number: "10001", title: "Cannot save", state: "new")
    stub_zammad(:post, "/api/v1/tickets?expand=true", status: 201, body: {
      id: id, number: number, title: title, state: state, updated_at: Time.current.iso8601
    })
  end

  it "creates a Zammad ticket on behalf of the admin and indexes it locally" do
    stub_ticket_create

    result = described_class.call(
      customer: customer,
      user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )

    expect(result).to be_success
    expect(result.model).to have_attributes(
      customer_id: customer.id,
      user_id: admin.id,
      zammad_ticket_id: 501,
      number: "10001",
      title: "Cannot save",
      state: "new"
    )
    expect(SupportTicketRead.last_read_at_for(user_id: admin.id, support_ticket_id: result.model.id)).to be_present
    expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/tickets?expand=true").with { |req|
      json = JSON.parse(req.body)
      req.headers["Authorization"].include?(zammad_token) &&
        req.headers["From"].to_s == "201" &&
        json["title"] == "Cannot save" &&
        json["group"] == "Users" &&
        json["customer_id"] == 201 &&
        json.dig("article", "type") == "web" &&
        json.dig("article", "sender") == "Customer" &&
        json.dig("article", "internal") == false &&
        json.dig("article", "content_type") == "text/plain" &&
        json.dig("article", "body") == "The save button does nothing."
    }
  end

  it "base64-encodes image uploads as article attachments" do
    stub_ticket_create(title: "Screenshot")
    upload = png_upload

    result = described_class.call(
      customer: customer,
      user: admin,
      params: { subject: "Screenshot", body: "See attached.", images: [ upload ] }
    )

    expect(result).to be_success
    expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/tickets?expand=true").with { |req|
      json = JSON.parse(req.body)
      attachment = json.dig("article", "attachments", 0)
      attachment && attachment["filename"] == "shot.png" &&
        attachment["mime-type"] == "image/png" &&
        attachment["data"] == Base64.strict_encode64(File.binread(UploadHelpers::PNG_FIXTURE))
    }
  end

  it "rejects a blank subject without writing locally or calling Zammad" do
    result = described_class.call(customer: customer, user: admin, params: { subject: "", body: "Hello" })

    expect(result).not_to be_success
    expect(result.errors).to have_key(:subject)
    expect(SupportTicket.count).to eq(0)
    expect(WebMock).not_to have_requested(:post, %r{/api/v1/tickets})
  end

  it "writes nothing locally when Zammad is unreachable" do
    stub_zammad(:post, "/api/v1/tickets?expand=true", status: 503, body: { error: "down" })

    result = described_class.call(
      customer: customer, user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )

    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.unavailable"))
    expect(SupportTicket.count).to eq(0)
  end

  it "refuses the platform owner" do
    result = described_class.call(
      customer: customer, user: owner,
      params: { subject: "Nope", body: "Should not create." }
    )
    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.owner_read_only"))
    expect(SupportTicket.count).to eq(0)
  end

  it "maps a Zammad identity conflict to support.errors.identity_conflict" do
    Support::ZammadUser.delete_all
    stub_zammad_search("users", query: "email:#{admin.email}", body: [
      { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], roles: [ "Agent" ] }
    ])

    result = described_class.call(
      customer: customer, user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )

    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.identity_conflict"))
    expect(SupportTicket.count).to eq(0)
  end

  it "reuses the local index row when Zammad already created the ticket" do
    stub_ticket_create
    first = described_class.call(
      customer: customer, user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )
    expect(first).to be_success

    second = described_class.call(
      customer: customer, user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )
    expect(second).to be_success
    expect(SupportTicket.count).to eq(1)
    expect(second.model.id).to eq(first.model.id)
  end

  it "refuses to adopt another customer's index row with the same Zammad ticket id" do
    other = create(:customer)
    foreign = create(:support_ticket, customer: other, user: create(:user, :admin, customer: other), zammad_ticket_id: 501)
    stub_ticket_create

    result = described_class.call(
      customer: customer, user: admin,
      params: { subject: "Cannot save", body: "The save button does nothing." }
    )

    expect(result).not_to be_success
    expect(result.messages).to include(I18n.t("support.errors.unavailable"))
    expect(foreign.reload.customer_id).to eq(other.id)
  end
end
