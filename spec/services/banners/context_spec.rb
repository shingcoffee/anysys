# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Context do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:now) { Time.zone.parse("2026-12-15 12:00:00") }

  after { Current.reset }

  describe ".for_request" do
    it "reads Current.platform_owner_context?" do
      Current.platform_owner_context = true
      context = described_class.for_request(user: admin, customer: customer, request_path: "/admin")

      expect(context).to be_platform_owner_context
      expect(context.request_path).to eq("/admin")
      expect(context.user).to eq(admin)
      expect(context.customer).to eq(customer)
    end

    it "is not platform-owner context when Current is false" do
      Current.platform_owner_context = false
      context = described_class.for_request(user: admin, customer: customer, request_path: "/admin")

      expect(context).not_to be_platform_owner_context
    end
  end

  describe "#viewer?" do
    it "requires both a user and a customer" do
      expect(described_class.new(user: admin, customer: customer)).to be_viewer
      expect(described_class.new(user: nil, customer: customer)).not_to be_viewer
      expect(described_class.new(user: admin, customer: nil)).not_to be_viewer
    end
  end

  describe "#dismissed_keys" do
    it "returns an empty Set when there is no viewer" do
      expect(described_class.new(user: nil, customer: customer).dismissed_keys).to eq(Set.new)
    end

    it "includes permanent and unexpired keys and drops expired TTL rows" do
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "keep-permanent", expires_at: nil)
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "keep-ttl", expires_at: now + 1.hour)
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "expired-ttl", expires_at: now)
      context = described_class.new(user: admin, customer: customer, now: now)

      expect(context.dismissed_keys).to eq(Set.new(%w[keep-permanent keep-ttl]))
      expect(context).to be_dismissed("keep-permanent")
      expect(context).not_to be_dismissed("expired-ttl")
    end
  end
end
