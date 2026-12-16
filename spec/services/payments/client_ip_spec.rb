# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::ClientIp do
  it "reads the request's remote IP" do
    expect(described_class.from(instance_double(ActionDispatch::Request, remote_ip: "203.0.113.9"))).to eq("203.0.113.9")
  end

  it "is nil for a caller without a remote IP" do
    expect(described_class.from(Object.new)).to be_nil
  end
end
