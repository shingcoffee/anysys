# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AnswerHistory do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: admin) }
  let(:questions) { [{ "prompt" => "Build these journeys?" }, { "prompt" => "Who confirms a booking?" }] }

  def build_answered(body)
    reply = create(:ai_assistant_message, conversation: conversation, customer: customer, role: "user", body: body)
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: admin,
                                        status: "running", stage: "processing",
                                        answers: [{ "message_id" => reply.id, "questions" => questions }])
  end

  it "does not repeat the prompts a reply from the questions form already quotes" do
    build = build_answered("Build these journeys?\nBuild them\n\nWho confirms a booking?\nStaff")

    expect(described_class.text(build)).to eq("Reply: Build these journeys?\nBuild them\n\nWho confirms a booking?\nStaff")
  end

  it "lists the prompts a reply typed in the composer leaves out" do
    build = build_answered("Yes, and staff confirm them.")

    expect(described_class.text(build))
      .to eq("- Build these journeys?\n- Who confirms a booking?\nReply: Yes, and staff confirm them.")
  end
end
