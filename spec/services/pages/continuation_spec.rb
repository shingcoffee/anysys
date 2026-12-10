# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pages::Continuation do
  let(:binding) { { customer_id: 42, page_id: 7 } }
  let(:bound_payload) { { "customer_id" => "42", "page_id" => "7" } }

  def forge(payload, purpose: described_class::PURPOSE, expires_in: described_class::EXPIRES_IN)
    Rails.application.message_verifier(described_class::PURPOSE)
         .generate(payload, purpose: purpose, expires_in: expires_in)
  end

  def sign(action_key: "enroll", prefill: {}, **overrides)
    described_class.sign(action_key: action_key, prefill: prefill, **binding.merge(overrides))
  end

  def verify(token, **overrides)
    described_class.verify(token, **binding.merge(overrides))
  end

  describe ".sign and .verify" do
    it "round-trips action_key and sanitized prefill" do
      token = sign(prefill: { "course" => "12", "bad-key" => "x" })

      expect(verify(token)).to eq(
        action_key: "enroll",
        prefill: { "course" => "12" }
      )
    end

    it "returns a payload with only action_key and prefill (no customer or page id)" do
      payload = verify(sign(prefill: { "course" => "12" }))

      expect(payload.keys).to contain_exactly(:action_key, :prefill)
    end

    it "returns nil on another tenant or another page" do
      token = sign(prefill: { "course" => "12" })

      expect(verify(token, customer_id: 43)).to be_nil
      expect(verify(token, page_id: 8)).to be_nil
    end

    it "returns nil for a signed payload without a binding" do
      token = forge({ "action_key" => "enroll", "prefill" => {} })

      expect(verify(token)).to be_nil
    end

    it "returns nil for a tampered token and does not raise" do
      token = sign

      expect { verify("#{token}x") }.not_to raise_error
      expect(verify("#{token}x")).to be_nil
    end

    it "returns nil after 3 days plus one second" do
      token = sign(prefill: { "course" => "12" })

      travel_to(3.days.from_now + 1.second) do
        expect(verify(token)).to be_nil
      end
    end

    it "returns nil for a token signed with another purpose" do
      token = forge({ "action_key" => "enroll", "prefill" => {} }.merge(bound_payload), purpose: "other")

      expect(verify(token)).to be_nil
    end

    it "returns nil for an oversized token" do
      expect(verify("x" * (described_class::MAX_TOKEN_BYTES + 1))).to be_nil
    end

    it "returns nil for garbage and non-string tokens" do
      expect(verify("%%%not-a-token")).to be_nil
      expect(verify(nil)).to be_nil
      expect(verify(123)).to be_nil
      expect(verify({})).to be_nil
    end

    it "drops invalid prefill keys and values on verify" do
      keys = (1..11).to_h { |n| [ "field_#{n}", n.to_s ] }
      token = forge({
        "action_key" => "enroll",
        "prefill" => keys.merge("course-id" => "1", "toolong" => "x" * 201, "nested" => { "a" => "b" })
      }.merge(bound_payload))

      expect(verify(token)).to eq(
        action_key: "enroll",
        prefill: (1..10).to_h { |n| [ "field_#{n}", n.to_s ] }
      )
    end

    it "rejects a signed payload whose action key is malformed" do
      token = forge({ "action_key" => "Enroll", "prefill" => { "course" => "12" } }.merge(bound_payload))

      expect(verify(token)).to be_nil
    end
  end
end
