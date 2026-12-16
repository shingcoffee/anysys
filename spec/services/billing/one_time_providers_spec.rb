# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::OneTimeProviders do
  before { allow(Billing::Onboarding).to receive(:call) }

  it "lists platform one-time gateways that accept the requested currency" do
    platform = ensure_platform_customer
    allow(Payments::EligibleGateways).to receive(:for).with(platform, currency: "USD")
      .and_return([Payments::Gateways::Stripe, Payments::Gateways::Paypal])
    allow(Payments::EligibleGateways).to receive(:for).with(platform, currency: "CNY")
      .and_return([Payments::Gateways::Stripe, Payments::Gateways::Alipay, Payments::Gateways::WechatPay])

    usd = described_class.call(currency: "USD").map { |entry| entry[:key] }
    cny = described_class.call(currency: "CNY").map { |entry| entry[:key] }
    expect(usd).to eq(%w[stripe paypal])
    expect(cny).to eq(%w[stripe alipay wechat_pay])
    expect(described_class.call(currency: "EUR")).to eq([])
  end

  it "leaves out configured gateways that cannot collect the currency" do
    platform = ensure_platform_customer
    %w[stripe paypal alipay wechat_pay].each do |provider|
      Payments::PlatformGateway.for_provider(provider).update!(available: true)
      Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: platform.id, provider: provider, mode: "sandbox") ||
        create(:payment_merchant_account, provider.to_sym, customer: platform)
    end

    expect(described_class.call(currency: "USD").map { |entry| entry[:key] }).to contain_exactly("stripe", "paypal")
    expect(described_class.call(currency: "CNY").map { |entry| entry[:key] }).to contain_exactly("stripe", "alipay", "wechat_pay")
  end

  it "returns nothing when the platform owner customer is missing" do
    allow(Customer).to receive(:find_by).with(id: Billing::Collector::PLATFORM_OWNER_CUSTOMER_ID).and_return(nil)
    expect(described_class.call(currency: "USD")).to eq([])
  end
end
