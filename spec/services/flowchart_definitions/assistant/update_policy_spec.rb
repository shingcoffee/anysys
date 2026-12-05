# frozen_string_literal: true

require "rails_helper"

RSpec.describe FlowchartDefinitions::Assistant::UpdatePolicy do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other) { create(:customer) }

  def decide(id, confirmed: false, tenant: customer, replaceable: nil)
    flowchart = { "name" => "Create Student" }
    flowchart["id"] = id if id
    described_class.call(flowchart: flowchart, customer: tenant, confirmed: confirmed, replaceable: replaceable)
  end

  it "allows a create, even when a flowchart with the same name exists" do
    create(:flowchart, customer: customer, name: "Create Student")

    result = decide(nil)

    expect(result).to be_permitted
    expect(result.existing_ids).to eq([])
  end

  it "blocks an unconfirmed update of a live customer-owned flowchart named by its id" do
    record = create(:flowchart, customer: customer, name: "Create Student")

    result = decide(record.id)

    expect(result).not_to be_permitted
    expect(result.existing_ids).to eq([record.id])
  end

  it "allows a confirmed update" do
    record = create(:flowchart, customer: customer, name: "Create Student")

    expect(decide(record.id, confirmed: true)).to be_permitted
  end

  it "allows rewriting only the flowchart the caller approved, even under the same name" do
    approved = create(:flowchart, customer: customer, name: "Create Student")
    twin = create(:flowchart, customer: customer, name: "Create Student")

    expect([decide(approved.id, replaceable: approved.id).permitted?, decide(twin.id, replaceable: approved.id).permitted?])
      .to eq([true, false])
  end

  it "does not treat another tenant's flowchart id as an update" do
    foreign = create(:flowchart, customer: other, name: "Create Student")

    result = decide(foreign.id)

    expect(result).to be_permitted
    expect(result.existing_ids).to eq([])
  end

  it "ignores an id that is not an integer" do
    record = create(:flowchart, customer: customer, name: "Create Student")

    expect(decide(record.id.to_s).existing_ids).to eq([])
  end
end
