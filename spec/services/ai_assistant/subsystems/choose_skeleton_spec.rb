# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::ChooseSkeleton do
  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:build) do
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                        blueprint: { "domain" => "Venue Bookings", "brief" => venue_brief })
  end
  let!(:calm) { create(:page_skeleton, key: "calm_clinic", name: "Calm clinic", description: "Best for healthcare forms.", position: 0) }
  let!(:bold) { create(:page_skeleton, key: "bold_blocks", name: "Bold blocks", category: "landing", description: "Best for launches.", position: 1) }

  def chat(*replies, calls: [])
    lambda do |messages, **|
      calls << messages
      reply = replies.shift
      reply.is_a?(Hash) && reply.key?(:outcome) ? reply : { outcome: :success, text: reply, raw: {} }
    end
  end

  it "picks one of the active skeletons from the brief" do
    create(:page_skeleton, key: "retired_look", archived: true)
    calls = []

    key = described_class.call(build: build, chat: chat({ page_skeleton: "bold_blocks" }.to_json, calls: calls))

    expect(key).to eq("bold_blocks")
    system, instruction = calls.sole
    expect(system[:content]).to eq(AiAssistant::Assistant::Prompt::Document.read("subsystem_skeleton"))
    expect(instruction[:content]).to include('"Staff record venue bookings', "- calm_clinic | general | Calm clinic: Best for healthcare forms.",
                                             "- bold_blocks | landing | Bold blocks: Best for launches.")
    expect(instruction[:content]).not_to include("retired_look", "bookings@club.test")
    expect(instruction[:content]).to end_with(described_class::ANSWER)
  end

  it "shows the model one worked example of the reply" do
    system = AiAssistant::Assistant::Prompt::Document.read("subsystem_skeleton")
    example = system[%r{<example_reply>(.*)</example_reply>}m, 1]
    listed = system[%r{<example_user_message>(.*)</example_user_message>}m, 1].scan(/^- (\w+) \|/).flatten

    expect(listed).to include(JSON.parse(example)["page_skeleton"])
  end

  it "sends a key that isn't listed back to the model and keeps the repaired choice" do
    calls = []

    key = described_class.call(build: build, chat: chat({ page_skeleton: "glassy" }.to_json, { page_skeleton: "calm_clinic" }.to_json, calls: calls))

    expect(key).to eq("calm_clinic")
    expect(calls.second.last[:content]).to include("glassy is not one of the listed keys. Choose one key from the Page skeletons list, copied exactly.")
  end

  it "chooses none once the attempts run out" do
    key = described_class.call(build: build, chat: chat("not json", { page_skeleton: "" }.to_json))

    expect(key).to be_nil
  end

  it "asks nothing when no skeleton is active" do
    PageSkeleton.update_all(archived: true)
    calls = []

    expect(described_class.call(build: build, chat: chat(calls: calls))).to be_nil
    expect(calls).to be_empty
  end
end
