# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::StartAgreementSignup do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }
  let(:subscription) do
    create(:payment_subscription, customer: customer, user: user, provider: "wechat_pay",
                                  currency: "cny", amount: 20.00, plan_name: "Gold",
                                  cycle: "monthly", status: "pending_sign",
                                  agreement_code: Payments::Subscription.generate_agreement_code)
  end
  let(:desktop_request) do
    instance_double(ActionDispatch::Request, user_agent: "Mozilla/5.0 (Macintosh)", remote_ip: "203.0.113.9")
  end
  let(:wechat_request) do
    instance_double(ActionDispatch::Request, user_agent: "Mozilla/5.0 MicroMessenger/8.0", remote_ip: "203.0.113.9")
  end
  let(:mobile_request) do
    instance_double(ActionDispatch::Request, user_agent: "Mozilla/5.0 (iPhone)", remote_ip: "203.0.113.9")
  end

  before do
    Current.customer = customer
    create(:payment_merchant_account, :wechat_pay, customer: customer)
    allow(Payments::Gateway).to receive(:sign_with_payment).and_return(
      prepay_payload: { "code_url" => "weixin://wxpay/bizpayurl" }, psp_transaction_id: "wx_prepay_1"
    )
  end

  after { Current.reset }

  def signup(sub: subscription, owner: user, request: desktop_request, openid: nil)
    described_class.call(customer: customer, user: owner, subscription: sub, request: request, openid: openid)
  end

  it "creates a period order keyed on created_at and a sign_with_payment attempt" do
    result = signup

    expect(result.status).to eq(:started)
    expect(result.flow).to eq(:qr)
    expect(result.prepay_payload).to eq("code_url" => "weixin://wxpay/bizpayurl")
    payment = result.payment
    expect(payment.status).to eq("pending")
    expect(payment.provider).to eq("wechat_pay")
    expect(payment.user_id).to eq(user.id)
    expect(payment.out_trade_no).to start_with("as-")
    expect(payment.flow).to eq("qr")
    order = payment.payment_order
    expect(order.external_ref).to eq(Payments::Order.subscription_period_ref(subscription.id, subscription.created_at.to_date))
    expect(order.amount).to eq(20.00)
    expect(order.currency).to eq("CNY")
    expect(order.subject).to eq("Gold")
    context = payment.attempt_context
    expect(context["operation"]).to eq("sign_with_payment")
    expect(context["subscription_id"]).to eq(subscription.id)
    expect(context["agreement_code"]).to eq(subscription.agreement_code)
    expect(context["client_ip"]).to eq("203.0.113.9")
    expect(context["request_serial"]).to be_present
    expect(Payments::Gateway).to have_received(:sign_with_payment).with(
      customer: customer, order: order, payment: payment, subscription: subscription, flow: :qr
    )
  end

  it "uses jsapi only when an openid is present inside WeChat" do
    result = signup(request: wechat_request, openid: "o-openid_abc")
    expect(result.flow).to eq(:jsapi)
    expect(result.payment.attempt_context["openid"]).to eq("o-openid_abc")
    expect(subscription.reload.metadata["payer_ref"]).to eq("o-openid_abc")
    expect(Payments::Gateway).to have_received(:sign_with_payment).with(hash_including(flow: :jsapi))
  end

  it "falls back to qr when WeChat UA has no openid" do
    expect(signup(request: wechat_request).flow).to eq(:qr)
  end

  it "keeps h5 for mobile non-WeChat browsers" do
    expect(signup(request: mobile_request).flow).to eq(:h5)
  end

  it "reuses an open unexpired attempt instead of minting another out_trade_no" do
    first = signup
    second = signup
    expect(second.payment.id).to eq(first.payment.id)
    expect(Payments::Payment.where(customer_id: customer.id).count).to eq(1)
    expect(Payments::Gateway).to have_received(:sign_with_payment).once
  end

  it "does not overwrite an existing payer_ref" do
    subscription.update!(metadata: { "payer_ref" => "o-existing" })
    signup(request: wechat_request, openid: "o-existing")
    expect(subscription.reload.metadata["payer_ref"]).to eq("o-existing")
  end

  it "rejects another member's subscription" do
    other = create(:user, :member, customer: customer)
    expect { signup(owner: other) }.to raise_error(Payments::Errors::TenantMismatch)
  end

  it "rejects a subscription from another tenant" do
    other_customer = create(:customer)
    Current.customer = other_customer
    foreign = create(:payment_subscription, customer: other_customer, user: create(:user, :member, customer: other_customer),
                                            provider: "wechat_pay", currency: "cny", status: "pending_sign",
                                            agreement_code: Payments::Subscription.generate_agreement_code)
    Current.customer = customer

    expect { signup(sub: foreign) }.to raise_error(Payments::Errors::TenantMismatch)
  end

  it "returns invalid when the subscription is not pending_sign" do
    subscription.update!(status: "active", next_charge_at: 1.month.from_now)
    result = signup
    expect(result.status).to eq(:invalid)
    expect(result.errors).to include(:not_pending_sign)
  end

  it "returns invalid for a non-wechat provider" do
    stripe_sub = create(:payment_subscription, customer: customer, user: user, provider: "stripe",
                                               payment_method: create(:payment_method, customer: customer, user: user),
                                               status: "pending_sign")
    result = described_class.call(customer: customer, user: user, subscription: stripe_sub,
                                  request: desktop_request)
    expect(result.status).to eq(:invalid)
    expect(result.errors).to include(:provider_mismatch)
  end

  it "returns invalid when openid format is wrong" do
    result = signup(openid: "bad openid!")
    expect(result.status).to eq(:invalid)
    expect(result.errors).to include(:openid_invalid)
  end

  it "returns invalid when openid does not match the stored payer_ref" do
    subscription.update!(metadata: { "payer_ref" => "o-stored" })
    result = signup(openid: "o-other")
    expect(result.status).to eq(:invalid)
    expect(result.errors).to include(:payer_ref_mismatch)
  end
end
