# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::ModelCall do
  def perform(result, alive: -> { true })
    described_class.new(chat: ->(*) { result }, alive: alive).call([])
  end

  describe ".text" do
    it "returns stripped text from a successful reply" do
      expect(described_class.text({ outcome: :success, text: "  hello  " })).to eq("hello")
    end

    it "returns nil when the outcome is not success or the text is blank" do
      expect(described_class.text({ outcome: :success, text: "  " })).to be_nil
      expect(described_class.text({ outcome: :unreachable, text: "later" })).to be_nil
      expect(described_class.text("nope")).to be_nil
    end
  end

  it "raises Stopped without calling the vendor when the build is no longer alive" do
    called = false
    chat = lambda do |*|
      called = true
      { outcome: :success, text: "hi" }
    end

    expect { described_class.new(chat: chat, alive: -> { false }).call([]) }.to raise_error(described_class::Stopped)
    expect(called).to be(false)
  end

  it "raises Unavailable when the vendor cannot give a reply" do
    expect { perform({ outcome: :unreachable }) }.to raise_error(described_class::Unavailable, "unreachable")
    expect { perform({ outcome: :empty }) }.to raise_error(described_class::Unavailable, "empty")
    expect { perform({ outcome: :success, text: "  " }) }.to raise_error(described_class::Unavailable, "success")
  end

  it "raises Rejected when the provider refuses the request" do
    expect { perform({ outcome: :configuration_error }) }.to raise_error(described_class::Rejected, "configuration_error")
  end

  it "returns a successful reply with text and passes other outcomes through" do
    success = { outcome: :success, text: "ok", raw: {} }
    budget = { outcome: :budget_exceeded, text: nil, raw: {} }

    expect(perform(success)).to eq(success)
    expect(perform(budget)).to eq(budget)
    expect(perform("nope")).to eq("nope")
  end

  it "forwards keyword options to the vendor call" do
    seen = nil
    chat = lambda do |_messages, **options|
      seen = options
      { outcome: :success, text: "ok" }
    end

    described_class.new(chat: chat).call([], tools: [:x], on_chunk: nil)

    expect(seen).to eq(tools: [:x], on_chunk: nil)
  end
end
