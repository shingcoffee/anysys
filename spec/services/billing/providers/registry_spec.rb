# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Providers do
  it "registers stripe, alipay, paypal and wechat_pay adapters with kinds and setup kinds" do
    expect(described_class::REGISTRY.keys).to contain_exactly("stripe", "alipay", "paypal", "wechat_pay")
    expect(described_class.supported?("paypal")).to be(true)
    expect(described_class.supported?("wechat_pay")).to be(true)
    expect(described_class.adapter_class("stripe")).to have_attributes(kind: :token, setup_kind: :stripe_setup, default_charge_status: :unknown)
    expect(described_class.adapter_class("paypal")).to have_attributes(kind: :token, setup_kind: :redirect, default_charge_status: :unknown)
    expect(described_class.adapter_class("alipay")).to have_attributes(kind: :agreement, setup_kind: :redirect, default_charge_status: :succeeded)
    expect(described_class.adapter_class("wechat_pay")).to have_attributes(kind: :agreement, setup_kind: :pay_and_sign, default_charge_status: :unknown)
  end

  it "offers adapters by currency and interval" do
    expect(Billing::Providers::Stripe.available?(currency: "USD", interval: "yearly")).to be(true)
    expect(Billing::Providers::Alipay.available?(currency: "CNY", interval: "monthly")).to be(true)
    expect(Billing::Providers::Alipay.available?(currency: "CNY", interval: "yearly")).to be(false)
    expect(Billing::Providers::Alipay.available?(currency: "USD", interval: "monthly")).to be(false)
    expect(Billing::Providers::Paypal.available?(currency: "USD", interval: "yearly")).to be(true)
    expect(Billing::Providers::Paypal.available?(currency: "CNY", interval: "monthly")).to be(false)
    expect(Billing::Providers::WechatPay.available?(currency: "CNY", interval: "monthly")).to be(true)
    expect(Billing::Providers::WechatPay.available?(currency: "CNY", interval: "yearly")).to be(false)
  end

  it "classifies vendor not-found payloads" do
    expect(Billing::Providers::Alipay.not_found?("sub_code" => "ACQ.TRADE_NOT_EXIST")).to be(true)
    expect(Billing::Providers::WechatPay.not_found?("err_code" => "ORDERNOTEXIST")).to be(true)
    expect(Billing::Providers::Paypal.not_found?("name" => "RESOURCE_NOT_FOUND")).to be(true)
    expect(Billing::Providers::Paypal.not_found?({}, Payments::Errors::ApiError.new("HTTP 404", code: 404, definitive: true))).to be(true)
    expect(Billing::Providers::Stripe.not_found?("error" => { "code" => "resource_missing" })).to be(false)
  end

  it "exposes token_attributes from the adapter" do
    expect(Billing::Providers::Paypal.token_attributes).to eq(brand: "paypal")
    expect(Billing::Providers::Stripe.token_attributes).to eq({})
    expect(Billing::Providers::Alipay.token_attributes).to eq({})
    expect(Billing::Providers::WechatPay.token_attributes).to eq({})
  end

  describe ".platform_gateways" do
    before { allow(Billing::Onboarding).to receive(:call) }

    it "returns the platform's eligible gateways for supported currencies only" do
      platform = ensure_platform_customer
      allow(Payments::EligibleGateways).to receive(:for).with(platform, currency: "usd").and_return([Payments::Gateways::Stripe])

      expect(described_class.platform_gateways("usd")).to eq([Payments::Gateways::Stripe])
      expect(described_class.platform_gateways("EUR")).to eq([])
    end

    it "returns nothing without the platform customer" do
      allow(Customer).to receive(:find_by).with(id: Billing::Collector::PLATFORM_OWNER_CUSTOMER_ID).and_return(nil)
      expect(Payments::EligibleGateways).not_to receive(:for)
      expect(described_class.platform_gateways("USD")).to eq([])
    end
  end

  it "describes a gateway with its label key, extra attributes and upper-cased currencies" do
    expect(described_class.descriptor(Payments::Gateways::Stripe, setup_kind: :stripe_setup)).to eq(
      key: "stripe", label_key: "comp_payments.gateways.stripe.name", setup_kind: :stripe_setup,
      supported_currencies: Payments::Gateways::Stripe.supported_currencies.map(&:upcase)
    )
    expect(described_class.descriptor(Payments::Gateways::Alipay).keys).to eq(%i[key label_key supported_currencies])
  end

  it "groups adapters by kind under the shared base" do
    expect(Billing::Providers::Stripe.superclass).to eq(Billing::Providers::TokenAdapter)
    expect(Billing::Providers::Paypal.superclass).to eq(Billing::Providers::TokenAdapter)
    expect(Billing::Providers::Alipay.superclass).to eq(Billing::Providers::AgreementAdapter)
    expect(Billing::Providers::WechatPay.superclass).to eq(Billing::Providers::AgreementAdapter)
    expect([Billing::Providers::TokenAdapter, Billing::Providers::AgreementAdapter].map(&:superclass))
      .to all(eq(Billing::Providers::Base))
  end

  it "pins the base adapter defaults" do
    base = Billing::Providers::Base
    expect(base).to have_attributes(default_charge_status: :unknown, token_attributes: {})
    expect(base.not_found?({ "error" => "missing" }, Payments::Errors::ApiError.new("HTTP 404", code: 404))).to be(false)

    adapter = base.new(build(:billing_payment_method))
    expect(adapter.persist_authorization_reference!({})).to be_nil
    expect(adapter.validate_identity!({})).to be_nil
    expect(adapter.psp_customer_id({})).to be_nil
    expect(adapter.apply_token!({}, nil)).to be_nil
    expect(adapter.agreement_attributes({})).to eq({})
    expect(adapter.remember_approval!(reference: "ref", action: { kind: :redirect, url: "https://example.test" })).to be_nil
    expect(adapter.pending_action(return_url: "https://example.test/return")).to be_nil
  end
end
