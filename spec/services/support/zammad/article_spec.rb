# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Zammad::Article do
  it "builds from an API hash and classifies agent/html/public" do
    article = described_class.from_api(
      id: 8,
      ticket_id: 3,
      sender: "Agent",
      from: "Support",
      created_by_id: 4,
      body: "<p>Hi</p>",
      content_type: "text/html",
      internal: false,
      created_at: "2026-12-17T10:00:00Z",
      attachments: [ { id: 9, filename: "shot.png", size: 12, preferences: { "Mime-Type" => "image/png" } } ]
    )
    expect(article).to be_agent
    expect(article).to be_html
    expect(article).to be_public
    expect(article.attachments.first).to have_attributes(id: 9, filename: "shot.png", content_type: "image/png")
  end

  it "treats internal agent notes as not public" do
    article = described_class.from_api(id: 1, sender: "Agent", internal: true, body: "note")
    expect(article).to be_agent
    expect(article).not_to be_public
  end

  it "treats a missing or nil internal flag as internal" do
    missing = described_class.from_api(id: 2, sender: "Agent", body: "note")
    omitted = described_class.from_api(id: 3, sender: "Agent", internal: nil, body: "note")
    expect(missing).not_to be_public
    expect(omitted).not_to be_public
    expect(missing.internal).to be true
    expect(omitted.internal).to be true
  end
end
