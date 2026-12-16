# frozen_string_literal: true

require "rails_helper"
require "ostruct"

RSpec.describe Payments::Contracts::Subscription do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }
  let(:payment_method) do
    create(:payment_method, customer: customer, user: user, provider: "stripe",
                            psp_payment_method_id: "pm_sub_contract", status: "active")
  end

  def form(attrs = {})
    described_class.new(OpenStruct.new).tap { |f| f.validate(attrs) }
  end

  def valid_token_attrs(overrides = {})
    {
      customer: customer, user: user, provider: "stripe", plan_name: "Gold",
      amount: 20.00, cycle: "monthly", currency: "usd", payment_method: payment_method
    }.merge(overrides)
  end

  def valid_wechat_attrs(overrides = {})
    {
      customer: customer, user: user, provider: "wechat_pay", plan_name: "Gold",
      amount: 20.00, cycle: "monthly", currency: "cny", payment_method: nil
    }.merge(overrides)
  end

  def error_on(contract, attribute)
    contract.errors.details[attribute].map { |detail| detail[:error] }
  end

  before do
    Current.customer = customer
    allow(Payments::RecurringGateways).to receive(:for) do |cust, **|
      next [] unless cust&.id == customer.id

      [Payments::Gateways::Stripe, Payments::Gateways::Paypal, Payments::Gateways::WechatPay]
    end
  end

  after { Current.reset }

  it "accepts a stripe token subscription" do
    expect(form(valid_token_attrs).errors).to be_empty
  end

  it "accepts a wechat_pay agreement subscription" do
    expect(form(valid_wechat_attrs).errors).to be_empty
  end

  it "rejects a missing plan_name" do
    expect(error_on(form(valid_token_attrs.merge(plan_name: nil)), :plan_name)).to include(:blank)
  end

  it "rejects a plan_name longer than the WeChat body limit" do
    expect(error_on(form(valid_token_attrs.merge(plan_name: "G" * 128)), :plan_name)).to include(:too_long)
  end

  it "rejects a non-positive amount" do
    expect(error_on(form(valid_token_attrs.merge(amount: 0)), :amount)).to include(:greater_than)
  end

  it "rejects an unknown cycle with the Rails inclusion symbol" do
    expect(error_on(form(valid_token_attrs.merge(cycle: "hourly")), :cycle)).to include(:inclusion)
  end

  it "rejects a currency the gateway does not support" do
    expect(error_on(form(valid_token_attrs.merge(currency: "cnyx")), :currency)).to include(:currency_unsupported)
  end

  it "rejects a provider that is not a member-flow recurring gateway" do
    expect(error_on(form(valid_token_attrs.merge(provider: "alipay")), :provider)).to include(:recurring_unavailable)
  end

  it "rejects a provider that RecurringGateways does not list for this customer" do
    allow(Payments::RecurringGateways).to receive(:for).and_return([Payments::Gateways::Stripe])

    expect(error_on(form(valid_wechat_attrs), :provider)).to include(:recurring_unavailable)
  end

  it "rejects an admin of this customer as :member_invalid" do
    admin = create(:user, :admin, customer: customer)
    expect(error_on(form(valid_token_attrs.merge(user: admin)), :user)).to include(:member_invalid)
  end

  it "rejects a member of another customer as :member_invalid" do
    other = create(:user, :member, customer: create(:customer))
    expect(error_on(form(valid_token_attrs.merge(user: other)), :user)).to include(:member_invalid)
  end

  it "requires a payment_method on token providers" do
    expect(error_on(form(valid_token_attrs.merge(payment_method: nil)), :payment_method)).to include(:blank)
  end

  it "rejects a pending vault placeholder as :payment_method_invalid" do
    pending = create(:payment_method, :pending_token, customer: customer, user: user, provider: "stripe")
    expect(error_on(form(valid_token_attrs.merge(payment_method: pending)), :payment_method))
      .to include(:payment_method_invalid)
  end

  it "rejects another member's card as :payment_method_invalid" do
    other = create(:user, :member, customer: customer)
    other_pm = create(:payment_method, customer: customer, user: other, provider: "stripe")
    expect(error_on(form(valid_token_attrs.merge(payment_method: other_pm)), :payment_method))
      .to include(:payment_method_invalid)
  end

  it "rejects a billing vault token as :payment_method_invalid" do
    platform = ensure_platform_customer(name: "Platform Owner")
    Current.customer = platform
    token = create(:payment_method, customer: platform, user_id: nil, billing_customer_id: customer.id,
                                    billing_authorized_by_id: user.id, provider: "stripe", status: "active")
    Current.customer = customer
    expect(error_on(form(valid_token_attrs.merge(payment_method: token)), :payment_method))
      .to include(:payment_method_invalid)
  end

  it "rejects a wechat_pay subscription that supplies a payment_method" do
    expect(error_on(form(valid_wechat_attrs.merge(payment_method: payment_method)), :payment_method))
      .to include(:payment_method_invalid)
  end

  it "rejects a non-cny wechat_pay currency" do
    expect(error_on(form(valid_wechat_attrs.merge(currency: "usd")), :currency)).to include(:currency_unsupported)
  end

  it "rejects a non-monthly wechat_pay cycle" do
    expect(error_on(form(valid_wechat_attrs.merge(cycle: "weekly")), :cycle)).to include(:cycle_unsupported)
  end

  it "rejects a second live wechat_pay subscription for the same member" do
    create(:payment_subscription, customer: customer, user: user, provider: "wechat_pay",
                                  currency: "cny", status: "pending_sign", external_ref: "wx-live")
    expect(error_on(form(valid_wechat_attrs), :user)).to include(:live_subscription_exists)
  end

  it "allows a wechat_pay subscription after the previous one is cancelled" do
    create(:payment_subscription, customer: customer, user: user, provider: "wechat_pay",
                                  currency: "cny", status: "cancelled", external_ref: "wx-done")
    expect(form(valid_wechat_attrs).errors).to be_empty
  end
end
