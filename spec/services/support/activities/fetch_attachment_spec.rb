# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Activities::FetchAttachment do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:ticket) { create(:support_ticket, customer: customer, user: admin, zammad_ticket_id: 501) }

  before do
    configure_zammad!
    create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
    create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
  end

  it "downloads an attachment that belongs to a public article" do
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/501?expand=true", body: [
      {
        id: 9, ticket_id: 501, sender: "Customer", internal: false, body: "see shot",
        attachments: [ { id: 44, filename: "shot.png", preferences: { "Mime-Type" => "image/png" } } ]
      }
    ])
    stub_request(:get, "#{zammad_url}/api/v1/ticket_attachment/501/9/44")
      .to_return(status: 200, body: "PNGDATA", headers: { "Content-Type" => "image/png" })

    result = described_class.call(ticket: ticket, viewer: admin, article_id: 9, attachment_id: 44)

    expect(result).to be_success
    expect(result.model).to include(filename: "shot.png", content_type: "image/png", data: "PNGDATA")
  end

  it "refuses attachments on internal articles" do
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/501?expand=true", body: [
      {
        id: 9, ticket_id: 501, sender: "Agent", internal: true, body: "note",
        attachments: [ { id: 44, filename: "secret.png" } ]
      }
    ])

    result = described_class.call(ticket: ticket, viewer: admin, article_id: 9, attachment_id: 44)
    expect(result).not_to be_success
    expect(WebMock).not_to have_requested(:get, %r{/api/v1/ticket_attachment/})
  end

  it "refuses an article_id that belongs to a different ticket" do
    stub_zammad(:get, "/api/v1/tickets/501?expand=true", body: { id: 501, title: ticket.title, state: "open" })
    stub_zammad(:get, "/api/v1/ticket_articles/by_ticket/501?expand=true", body: [
      {
        id: 9, ticket_id: 777, sender: "Customer", internal: false, body: "see shot",
        attachments: [ { id: 44, filename: "shot.png", preferences: { "Mime-Type" => "image/png" } } ]
      }
    ])

    result = described_class.call(ticket: ticket, viewer: admin, article_id: 9, attachment_id: 44)
    expect(result).not_to be_success
    expect(WebMock).not_to have_requested(:get, %r{/api/v1/ticket_attachment/})
  end
end
