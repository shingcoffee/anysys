# frozen_string_literal: true

require "rails_helper"

RSpec.describe FlowchartDefinitions::Catalog do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other) { create(:customer) }

  it "lists live customer-owned flowcharts for this tenant only, each with its id" do
    first = create(:flowchart, customer: customer, name: "Create Student")
    second = create(:flowchart, customer: customer, name: "Create Student")
    create(:flowchart, customer: other, name: "Create Student")
    create(:flowchart, :shared_type, name: "Save page record")

    docs = described_class.for_customer(customer.id)
    expect(docs.map { |row| row["id"] }).to eq([first.id, second.id])
    expect(docs.first).to include(
      "id" => first.id,
      "name" => "Create Student",
      "status" => "draft"
    )
    expect(docs.first.keys).not_to include("entity_name", "crud_type", "shared")
  end

  it "adds the shared flowcharts a page may use, after the customer's own" do
    own = create(:flowchart, customer: customer, name: "Notify")
    shared = create(:flowchart, :shared_type, name: "Save page record")
    create(:flowchart, customer: other, name: "Foreign")

    docs = described_class.for_pages(customer.id)

    expect(docs.map { |row| row["id"] }).to eq([own.id, shared.id])
    expect(docs.last).to include("id" => shared.id, "shared" => true)
    expect(docs.first).not_to have_key("shared")
  end
end
