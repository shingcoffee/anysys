# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Message do
  def build(**attrs)
    described_class.new(key: "src-one", source: :src, severity: :info, body: "Hello", **attrs)
  end

  it "accepts a well-formed key and known severity" do
    message = build(title: "Notice")

    expect(message.key).to eq("src-one")
    expect(message.source).to eq(:src)
    expect(message.severity).to eq(:info)
    expect(message.title).to eq("Notice")
    expect(message.body).to eq("Hello")
    expect(message.actions).to eq([])
    expect(message.dismissal).to be_nil
  end

  it "rejects a key that does not match KEY_FORMAT" do
    expect { build(key: "Not Valid") }.to raise_error(ArgumentError, /invalid banner key/)
    expect { build(key: "foo--bar") }.to raise_error(ArgumentError, /invalid banner key/)
    expect { build(key: "") }.to raise_error(ArgumentError, /invalid banner key/)
  end

  it "rejects a key longer than KEY_MAX_LENGTH" do
    expect { build(key: "a" * (Banners::KEY_MAX_LENGTH + 1)) }
      .to raise_error(ArgumentError, /invalid banner key/)
  end

  it "rejects an unknown severity" do
    expect { build(severity: :urgent) }.to raise_error(ArgumentError, /unknown banner severity/)
  end

  it "is dismissible only when dismissal is present" do
    expect(build).not_to be_dismissible
    expect(build(dismissal: Banners::Dismissal.new(label: "Hide"))).to be_dismissible
  end
end
