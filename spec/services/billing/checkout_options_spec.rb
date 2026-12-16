# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::CheckoutOptions do
  let(:customer) { create(:customer) }
  let(:plan) { create(:billing_plan, amount_usd: 29, amount_cny: 199, interval: "monthly") }

  def offer(one_time:, renewal: {})
    allow(Billing::OneTimeProviders).to receive(:call).and_return(one_time.map { |key| { key: key } })
    allow(Billing::AvailableProviders).to receive(:call).and_return(renewal.map { |key, kind| { key: key, setup_kind: kind } })
  end

  def options = described_class.for_plan(customer: customer, plan: plan, currency: "CNY")

  def summary = options.map { |option| [option.key, option.one_time, option.renewal] }

  it "offers one-time payment only when renewals are invoiced manually" do
    Billing::Settings.current.update!(collection_mode: "manual")
    offer(one_time: %w[alipay wechat_pay], renewal: { "alipay" => :redirect, "wechat_pay" => :pay_and_sign })

    expect(summary).to eq([["alipay", true, nil], ["wechat_pay", true, nil]])
    expect(Billing::AvailableProviders).not_to have_received(:call)
  end

  it "keeps a renewal-capable provider for renewals when renewals are charged automatically" do
    Billing::Settings.current.update!(collection_mode: "gateway")
    offer(one_time: %w[wechat_pay alipay], renewal: { "wechat_pay" => :pay_and_sign, "alipay" => :redirect, "paypal" => :redirect })

    expect(summary).to eq([["wechat_pay", true, :pay_and_sign], ["alipay", true, :setup], ["paypal", false, :setup]])
    expect(options.find { |option| option.key == "paypal" }).to be_setup
    expect(Billing::AvailableProviders).to have_received(:call).with(customer: customer, currency: "CNY", interval: "monthly").at_least(:once)
  end

  it "skips a sign-while-paying provider that cannot take the payment itself" do
    Billing::Settings.current.update!(collection_mode: "gateway")
    offer(one_time: [], renewal: { "wechat_pay" => :pay_and_sign })

    expect(options).to be_empty
  end

  it "puts the default saved method first while it can still collect" do
    Billing::Settings.current.update!(collection_mode: "gateway")
    offer(one_time: %w[alipay], renewal: { "alipay" => :redirect })
    method = create(:billing_payment_method, :active, customer: customer, provider: "alipay")
    allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)

    expect(options.first).to have_attributes(key: Billing::CheckoutOptions::SAVED, payment_method: method)
    expect(options.first).to be_saved

    allow(Billing::Providers).to receive(:readiness_reason).and_return(:gateway_unavailable)
    expect(options.map(&:key)).to eq(%w[alipay])
  end

  it "ignores another tenant's default method" do
    Billing::Settings.current.update!(collection_mode: "gateway")
    offer(one_time: %w[alipay], renewal: { "alipay" => :redirect })
    create(:billing_payment_method, :active, customer: create(:customer), provider: "alipay")
    allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)

    expect(options.map(&:key)).to eq(%w[alipay])
  end
end
