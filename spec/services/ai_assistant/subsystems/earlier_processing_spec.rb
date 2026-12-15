# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::EarlierProcessing do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:need) { { "name" => "Record a booking: Booking details", "journey" => "record_booking", "step" => "booking" } }
  let(:domain) { create(:entity_domain, customer: customer) }

  def build_for(customer: self.customer, status: "finished", needs: [need], processing: {}, domain_id: domain.id)
    conversation = create(:ai_assistant_conversation, customer: customer, user: admin)
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: admin, status: status,
                                        stage: "report", results: { "domain_id" => domain_id, "needs" => needs, "processing" => processing })
  end

  def written(flowchart, status: "created") = { need["name"] => { "status" => status, "flowchart_id" => flowchart.id } }

  it "finds the flowchart the newest earlier build recorded for the same journey step" do
    older = create(:flowchart, customer: customer, name: need["name"])
    newer = create(:flowchart, customer: customer, name: need["name"])
    build_for(processing: written(older))
    build_for(processing: written(newer))

    expect(described_class.find(build_for(status: "running"), need)).to eq(newer)
  end

  it "looks only at earlier builds of the same domain" do
    elsewhere = create(:flowchart, customer: customer, name: need["name"])
    build_for(processing: written(elsewhere), domain_id: create(:entity_domain, customer: customer).id)

    expect(described_class.find(build_for(status: "running"), need)).to be_nil
    expect(described_class.find(build_for(status: "running", domain_id: nil), need)).to be_nil
  end

  it "ignores a flowchart that only shares the need's name" do
    create(:flowchart, customer: customer, name: need["name"])

    expect(described_class.find(build_for(status: "running"), need)).to be_nil
  end

  it "matches the journey step, not the need's name" do
    flowchart = create(:flowchart, customer: customer)
    build_for(needs: [need.merge("step" => "guests")], processing: written(flowchart))

    expect(described_class.find(build_for(status: "running"), need)).to be_nil
  end

  it "skips processing that was never written, a deleted flowchart and another tenant's build" do
    unwritten = create(:flowchart, customer: customer)
    deleted = create(:flowchart, customer: customer)
    deleted.update_column(:status, "deleted")
    foreign = create(:flowchart, customer: create(:customer))
    build_for(processing: written(unwritten, status: "failed"))
    build_for(processing: written(deleted))
    build_for(customer: foreign.customer, processing: written(foreign))

    expect(described_class.find(build_for(status: "running"), need)).to be_nil
  end
end
