# frozen_string_literal: true

require "rails_helper"
require_relative "../../services/billing/partition_b_helpers"

RSpec.describe Billing::PaymentMethod, type: :model do
  include BillingPartitionBHelpers

  it "keeps pending methods visible without making them default-ready" do
    aggregate = billing_aggregate
    pending = create(:billing_payment_method, customer: aggregate.fetch(:tenant), provider: "stripe", merchant_account: aggregate.fetch(:account), status: "pending")
    expect(described_class.where(customer_id: pending.customer_id)).to include(pending)
    expect(described_class.default_method).not_to include(pending)
    expect(Billing::Activities::MakeDefaultPaymentMethod.call(customer: pending.customer, payment_method: pending).reason).to eq(:method_inactive)
    expect(aggregate.fetch(:method).reload.is_default).to be(true)
  end

  it "requires persistent request identity" do
    method = build(:billing_payment_method, request_key: nil)
    expect(method).not_to be_valid
    expect(method.errors[:request_key]).to be_present
  end

  describe "#authorization_expired?" do
    it "compares the authorization window with the given time, inclusive of the boundary" do
      expires_at = Time.zone.parse("2026-03-01 12:00")
      method = described_class.new(authorization_expires_at: expires_at)

      expect(method.authorization_expired?(expires_at - 1.second)).to be(false)
      expect(method.authorization_expired?(expires_at)).to be(true)
      expect(described_class.new(authorization_expires_at: nil).authorization_expired?(expires_at)).to be(false)
    end

    it "defaults to the current time" do
      expect(described_class.new(authorization_expires_at: 1.minute.ago).authorization_expired?).to be(true)
      expect(described_class.new(authorization_expires_at: 1.minute.from_now).authorization_expired?).to be(false)
    end
  end

  describe "#lapsed?" do
    it "is true for removed methods and unfinished authorizations past their window" do
      expect(described_class.new(status: "removed")).to be_lapsed
      expect(described_class.new(status: "pending", authorization_expires_at: 1.minute.ago)).to be_lapsed
      expect(described_class.new(status: "failed", authorization_expires_at: 1.minute.ago)).to be_lapsed
    end

    it "is false for active methods and unfinished authorizations still in their window" do
      expect(described_class.new(status: "active", authorization_expires_at: 1.minute.ago)).not_to be_lapsed
      expect(described_class.new(status: "pending", authorization_expires_at: 1.minute.from_now)).not_to be_lapsed
      expect(described_class.new(status: "pending", authorization_expires_at: nil)).not_to be_lapsed
    end
  end

  describe "#owns_vault_token?" do
    let(:method) { described_class.new(provider: "stripe", customer_id: 42, authorized_by_id: 7) }
    let(:token_attributes) do
      { provider: "stripe", customer_id: Billing::Collector::PLATFORM_OWNER_CUSTOMER_ID, user_id: nil,
        billing_customer_id: 42, billing_authorized_by_id: 7 }
    end

    it "accepts a platform token bound to this tenant and authorizing administrator" do
      expect(method.owns_vault_token?(Payments::PaymentMethod.new(token_attributes))).to be(true)
    end

    it "rejects tokens that differ in provider, owner, user, tenant or administrator" do
      { provider: "paypal", customer_id: 42, user_id: 3, billing_customer_id: 43, billing_authorized_by_id: 8 }.each do |field, value|
        token = Payments::PaymentMethod.new(token_attributes.merge(field => value))
        expect(method.owns_vault_token?(token)).to be(false), "expected #{field}=#{value.inspect} to be rejected"
      end
    end

    it "checks the vault owner passed in" do
      token = Payments::PaymentMethod.new(token_attributes.merge(customer_id: 99))
      expect(method.owns_vault_token?(token)).to be(false)
      expect(method.owns_vault_token?(token, owner_id: 99)).to be(true)
    end
  end
end
