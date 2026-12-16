# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Gateways do
  describe ".for" do
    it "resolves a registered gateway by key (string or symbol)" do
      expect(described_class.for("stripe")).to eq(Payments::Gateways::Stripe)
      expect(described_class.for(:alipay)).to eq(Payments::Gateways::Alipay)
    end

    it "raises ArgumentError for an unknown gateway key" do
      expect { described_class.for("does_not_exist") }
        .to raise_error(ArgumentError, /unknown payment gateway/)
    end
  end

  describe ".find" do
    it "resolves a registered gateway by key (string or symbol)" do
      expect(described_class.find("stripe")).to eq(Payments::Gateways::Stripe)
      expect(described_class.find(:wechat_pay)).to eq(Payments::Gateways::WechatPay)
    end

    it "returns nil for an unknown, blank or non-string key" do
      expect(described_class.find("does_not_exist")).to be_nil
      expect(described_class.find(nil)).to be_nil
      expect(described_class.find("")).to be_nil
      expect(described_class.find(["stripe"])).to be_nil
    end
  end

  describe ".display_name_for" do
    it "returns the registered gateway's display name" do
      expect(described_class.display_name_for("stripe")).to eq(Payments::Gateways::Stripe.display_name)
    end

    it "falls back to the raw key for an unknown or blank provider" do
      expect(described_class.display_name_for("legacy_psp")).to eq("legacy_psp")
      expect(described_class.display_name_for(nil)).to eq("")
    end
  end

  describe ".keys / .all" do
    it "exposes every registered gateway" do
      expect(described_class.keys).to include(:alipay, :wechat_pay, :stripe, :paypal)
      expect(described_class.all).to include(
        Payments::Gateways::Alipay, Payments::Gateways::WechatPay,
        Payments::Gateways::Stripe, Payments::Gateways::Paypal
      )
    end
  end
end
