# frozen_string_literal: true

require "rails_helper"

RSpec.describe Journeys::PageFactory do
  let(:customer) { create(:customer) }
  let(:entity) do
    create(:entity, customer: customer, name: "Member", property_schema: [
      { "name" => "Phone", "name_slug" => "phone", "html_type" => "tel" },
      { "name" => "Notes", "name_slug" => "notes", "html_type" => "textarea" }
    ].to_json)
  end
  let(:factory) { described_class.new(customer: customer) }

  it "stores sanitized presentation with skeleton auto and applies field hints" do
    page = factory.create(
      entity, "join_member", EntityAttributeAudience::PUBLIC,
      name: "Join: Your details",
      only: %w[phone notes],
      presentation: {
        "skeleton" => "spotlight",
        "eyebrow" => "Join the club",
        "title" => "Your details",
        "subtitle" => "  Open a membership.  ",
        "highlights" => [{ "icon" => "nope", "title" => "Search", "body" => "Find venues." }],
        "note" => "We never share your email.",
        "field_hints" => [{ "field" => "phone", "placeholder" => "Mobile", "help_text" => "We text you here." },
                          { "field" => "notes", "placeholder" => "Anything we should know" }]
      }
    )

    expect(factory.errors).to eq([])
    stored = page.configuration_json["presentation"]
    expect(stored["skeleton"]).to eq("auto")
    expect(stored["eyebrow"]).to eq("Join the club")
    expect(stored["title"]).to eq("Your details")
    expect(stored["subtitle"]).to eq("Open a membership.")
    expect(stored["highlights"].first["icon"]).to eq("check")
    phone = page.input_fields.find { |field| field["property_slug"] == "phone" }
    notes = page.input_fields.find { |field| field["property_slug"] == "notes" }
    expect(phone["placeholder"]).to eq("Mobile")
    expect(phone["help_text"]).to eq("We text you here.")
    expect(notes["placeholder"]).to eq("Anything we should know")
    expect(page.name).to eq("Join: Your details")
  end
end
