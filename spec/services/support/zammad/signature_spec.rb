# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Zammad::Signature do
  let(:secret) { "webhook-secret" }
  let(:body) { %({"ticket":{"id":1}}) }
  let(:header) { "sha1=#{OpenSSL::HMAC.hexdigest("SHA1", secret, body)}" }

  it "accepts a matching sha1 HMAC of the raw body" do
    expect(described_class.valid?(raw_body: body, header: header, secret: secret)).to be true
  end

  it "rejects a tampered body" do
    expect(described_class.valid?(raw_body: '{"ticket":{"id":2}}', header: header, secret: secret)).to be false
  end

  it "rejects a missing or blank header" do
    expect(described_class.valid?(raw_body: body, header: nil, secret: secret)).to be false
    expect(described_class.valid?(raw_body: body, header: "", secret: secret)).to be false
  end

  it "rejects a blank secret" do
    expect(described_class.valid?(raw_body: body, header: header, secret: "")).to be false
  end
end
