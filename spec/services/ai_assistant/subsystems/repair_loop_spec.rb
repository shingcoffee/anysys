# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::RepairLoop do
  def run(replies, attempts: 3)
    messages = [{ role: "user", content: "design" }]
    seen = []
    chat = lambda do |msgs|
      seen << msgs.map(&:dup)
      replies.shift
    end
    outcome = described_class.call(chat: chat, messages: messages, attempts: attempts, reply: "the fixed object") do |reply|
      reply["ok"] ? reply["value"] : Array(reply["problems"])
    end
    [outcome, seen, messages]
  end

  def ok(value) = { outcome: :success, text: { "ok" => true, "value" => value }.to_json }
  def bad(*problems) = { outcome: :success, text: { "ok" => false, "problems" => problems }.to_json }

  it "returns the value from the first usable reply" do
    outcome, seen, = run([ok("done")])

    expect(outcome.value).to eq("done")
    expect(outcome.problems).to eq([])
    expect(seen.size).to eq(1)
  end

  it "sends problems back as the assistant text plus a repair message, leaving the opening messages alone" do
    outcome, seen, messages = run([bad("missing name"), ok("fixed")])

    expect(outcome.value).to eq("fixed")
    expect(seen.second).to include(
      { role: "assistant", content: bad("missing name")[:text] },
      { role: "user", content: "Fix these problems and reply with the fixed object only:\n- missing name" }
    )
    expect(messages).to eq([{ role: "user", content: "design" }])
  end

  it "treats a non-JSON reply as NOT_JSON" do
    _outcome, seen, = run([{ outcome: :success, text: "not json" }, ok("ok")])

    expect(seen.second.last).to eq(role: "user", content: "Fix these problems and reply with the fixed object only:\n- #{described_class::NOT_JSON}")
  end

  it "gives up after attempts with the last problems" do
    outcome, seen, = run([bad("a"), bad("b")], attempts: 2)

    expect(outcome.value).to be_nil
    expect(outcome.problems).to eq(["b"])
    expect(seen.size).to eq(2)
  end

  it "asks for the whole corrected JSON object by default" do
    seen = []
    chat = lambda do |msgs|
      seen << msgs
      seen.size == 1 ? bad("a", "b") : ok("fixed")
    end
    described_class.call(chat: chat, messages: [], attempts: 2) { |reply| reply["ok"] ? reply["value"] : reply["problems"] }

    expect(seen.last.last[:content]).to eq("Fix these problems and reply with the whole corrected JSON object only:\n- a\n- b")
  end

  it "returns NO_REPLY when there is no text" do
    outcome, seen, = run([{ outcome: :budget_exceeded, text: nil }])

    expect(outcome.value).to be_nil
    expect(outcome.problems).to eq([described_class::NO_REPLY])
    expect(seen.size).to eq(1)
  end
end
