# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::AuthorEntities do
  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: user) }
  let(:build) do
    AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: user,
                                        blueprint: { "domain" => "Venue Bookings", "brief" => venue_brief })
  end

  def chat(*replies)
    lambda do |*|
      reply = replies.shift
      reply.is_a?(Hash) && reply.key?(:outcome) ? reply : { outcome: :success, text: reply, raw: {} }
    end
  end

  it "puts the last repair problems on the result when the replies stay unusable" do
    result = described_class.call(build: build, flows: AiAssistant::Subsystems::Flows.new(venue_flows),
                                  chat: chat(*(["not json"] * described_class::ATTEMPTS)))

    expect(result).to have_attributes(ok: false, problems: [AiAssistant::Subsystems::RepairLoop::NOT_JSON],
                                      errors: [I18n.t("ai_assistant.subsystems.build.entities_failed")])
  end
end
