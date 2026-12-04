# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::Messages do
  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:build) do
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                        blueprint: { "domain" => "School" })
  end

  before do
    allow(AiAssistant::Stream).to receive(:broadcast_message)
    allow(AiAssistant::Stream).to receive(:broadcast_message_replace)
  end

  def post(for_build, body) = described_class.post(for_build, body)

  it "broadcasts the new message and re-renders earlier messages of the same build" do
    other = AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                                blueprint: { "domain" => "Other" }, status: "finished")
    other_message = post(other, "other build")
    earlier = post(build, "started")
    posted = post(build, "done")

    described_class.broadcast(build, posted)

    expect(AiAssistant::Stream).to have_received(:broadcast_message).with(posted)
    expect(AiAssistant::Stream).to have_received(:broadcast_message_replace).with(earlier)
    expect(AiAssistant::Stream).not_to have_received(:broadcast_message_replace).with(other_message)
    expect(posted.metadata_json).to include("subsystem_build" => { "id" => build.id })
  end

  it "logs a broadcast failure instead of raising" do
    posted = post(build, "done")
    allow(AiAssistant::Stream).to receive(:broadcast_message).and_raise(RuntimeError, "cable down")
    allow(Rails.logger).to receive(:error)

    expect { described_class.broadcast(build, posted) }.not_to raise_error
    expect(Rails.logger).to have_received(:error).with(
      a_string_including("[ai_assistant.subsystem_build] broadcast failed", "build=#{build.id}", "RuntimeError: cable down")
    )
  end
end
