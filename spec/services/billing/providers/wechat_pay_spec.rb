# frozen_string_literal: true
require "rails_helper"
require_relative "../partition_b_helpers"

RSpec.describe Billing::Providers::WechatPay do
  include BillingPartitionBHelpers
  before { allow_test_root_transaction }

  def enable_wechat_recurring(aggregate)
    Payments::PlatformGateway.for_provider("wechat_pay").update!(available: true)
    account = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: aggregate.fetch(:platform).id, provider: "wechat_pay", mode: "sandbox") ||
      create(:payment_merchant_account, :wechat_pay, customer: aggregate.fetch(:platform))
    account.write_credentials(api_key_v2: "192006250b4c09247ec02edce69f6a2d", papay_plan_id: "123")
    account.save!
    allow(Billing::AvailableProviders).to receive(:call).and_return(
      [{ key: "wechat_pay", setup_kind: :pay_and_sign, supported_currencies: %w[CNY] }]
    )
    allow(Billing::OneTimeProviders).to receive(:call).and_return(
      [{ key: "wechat_pay", label_key: "comp_payments.gateways.wechat_pay.name", supported_currencies: %w[CNY] }]
    )
    account
  end

  def add_notice(code:, contract_id:, plan_id: "123", openid: "oABC")
    { "change_type" => "ADD", "contract_code" => code, "contract_id" => contract_id,
      "plan_id" => plan_id, "openid" => openid, "mch_id" => "wx_1" }
  end

  it "refuses SetUpPaymentMethod and requires pay-and-sign on an invoice" do
    aggregate = billing_aggregate(currency: "CNY")
    enable_wechat_recurring(aggregate)
    result = Billing::Activities::SetUpPaymentMethod.call(
      customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "wechat_pay",
      request_key: SecureRandom.uuid,
      return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods"
    )
    expect(result).to have_attributes(status: :invalid, reason: :pay_and_sign_required)
  end

  it "signs during one-time payment, activates on ADD, collects the next invoice pending, then revokes on DELETE" do
    aggregate = billing_aggregate(currency: "CNY")
    account = enable_wechat_recurring(aggregate)
    aggregate.fetch(:method).update!(is_default: false)
    allow(Payments::Gateway).to receive(:sign_with_payment).and_return(prepay_payload: { "code_url" => "weixin://wxpay/bizpayurl?pr=sign" })

    started = Billing::Activities::StartOneTimePayment.call(
      invoice: aggregate.fetch(:invoice), provider: "wechat_pay",
      actor: aggregate.fetch(:actor), authorize_renewal: true,
      request: OpenStruct.new(user_agent: "Mozilla/5.0", remote_ip: "1.2.3.4")
    )
    expect(started.status).to eq(:action_required)
    attempt = aggregate.fetch(:invoice).collection_attempts.sole
    expect(attempt.payment.attempt_context["operation"]).to eq("sign_with_payment")
    expect(attempt.payment.attempt_context["request_serial"]).to be_present
    expect(attempt).to be_one_time
    method = Billing::PaymentMethod.find(attempt.payment.attempt_context.fetch("billing_renewal_method_id"))
    expect(method.customer_id).to eq(aggregate.fetch(:tenant).id)
    expect(method.provider).to eq("wechat_pay")
    expect(method.status).to eq("pending")
    expect(method.authorization_reference).to eq(method.payments_subscription.agreement_code)
    expect(method.authorization_reference).to match(/\Aac[0-9A-Za-z]{30}\z/)
    expect(Payments::Gateway).to have_received(:sign_with_payment).with(hash_including(
      subscription: method.payments_subscription, merchant_account: account
    ))

    confirmed = Billing::PaymentAuthorization.handle_verified_event!(account: account, payload: add_notice(
      code: method.authorization_reference, contract_id: "WxContract1"
    ))
    expect(confirmed.status).to eq(:active)
    expect(method.reload).to be_active
    expect(method.is_default).to be(true)
    expect(method.payments_subscription.reload.psp_agreement_id).to eq("WxContract1")
    expect(method.payments_subscription.metadata["openid"]).to eq("oABC")
    expect(method.payments_subscription.next_charge_at).to be_nil

    allow(Payments::Gateway).to receive(:query).and_return(
      status: :succeeded, psp_transaction_id: "wx_pay_1", amount: BigDecimal("100"), currency: "CNY", settled_at: Time.current
    )
    Billing::Collector.collect(aggregate.fetch(:invoice), trigger: :reconcile)
    expect(aggregate.fetch(:invoice).reload).to be_paid

    renewal = Billing::Activities::GenerateInvoice.call(
      subscription: aggregate.fetch(:subscription).reload, purpose: "renewal",
      idempotency_key: "renewal:#{aggregate.fetch(:subscription).id}",
      period_start: aggregate.fetch(:subscription).current_period_end,
      period_end: aggregate.fetch(:subscription).current_period_end + 1.month,
      terms_snapshot: aggregate.fetch(:invoice).terms_snapshot
    )
    Billing::Activities::FinalizeInvoice.call(invoice: renewal)
    allow(Payments::Gateway).to receive(:charge_subscription).and_return(status: :pending, raw: { "result_code" => "SUCCESS" })
    collected = Billing::Collector.collect(renewal)
    expect(collected.status).to eq(:pending)
    renewal_attempt = renewal.collection_attempts.sole
    expect(renewal_attempt.payment.flow).to eq("jsapi")
    expect(renewal_attempt.payment.attempt_context["operation"]).to eq("charge_subscription")
    expect(renewal_attempt.payment_method).to eq(method)

    allow(Payments::Gateway).to receive(:query).and_return(
      status: :succeeded, psp_transaction_id: "wx_pap_1", amount: BigDecimal("100"), currency: "CNY", settled_at: Time.current
    )
    reconciled = Billing::Collector.collect(renewal.reload, trigger: :reconcile)
    expect(reconciled.status).to eq(:succeeded)

    deleted = Billing::PaymentAuthorization.handle_verified_event!(account: account, payload: {
      "change_type" => "DELETE", "contract_code" => method.authorization_reference, "contract_id" => "WxContract1",
      "plan_id" => "123"
    })
    expect(deleted.reason).to eq(:authorization_revoked)
    expect(method.reload.status).to eq("failed")
  end

  it "rejects forged contract_code, wrong plan_id, and another merchant account" do
    aggregate = billing_aggregate(currency: "CNY")
    account = enable_wechat_recurring(aggregate)
    method = create(:billing_payment_method, :wechat_pay, customer: aggregate.fetch(:tenant),
      merchant_account: account, authorized_by_id: aggregate.fetch(:actor).id)
    code = Payments::Subscription.generate_agreement_code
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "wechat_pay", currency: "cny",
      managed_by: "billing", status: "pending_sign", agreement_code: code,
      external_ref: "billing-pm-#{method.customer_id}-wechat_pay-#{method.id}")
    method.update!(payments_subscription: mandate, authorization_reference: code)
    other = create(:payment_merchant_account, :wechat_pay, :production, customer: aggregate.fetch(:platform))
    other.write_credentials(api_key_v2: "192006250b4c09247ec02edce69f6a2d", papay_plan_id: "123")
    other.save!

    expect(described_class.correlate(account: account, payload: add_notice(code: "acForgedCode0000000000000000001", contract_id: "WxX"))).to be_nil
    expect(described_class.correlate(account: account, payload: add_notice(code: code, contract_id: "WxX", plan_id: "999"))).to be_nil
    expect(described_class.correlate(account: other, payload: add_notice(code: code, contract_id: "WxX"))).to be_nil
  end

  it "uses query_agreement for a server-side confirm" do
    aggregate = billing_aggregate(currency: "CNY")
    account = enable_wechat_recurring(aggregate)
    method = create(:billing_payment_method, :wechat_pay, customer: aggregate.fetch(:tenant),
      merchant_account: account, authorized_by_id: aggregate.fetch(:actor).id, requested_default: true)
    code = Payments::Subscription.generate_agreement_code
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "wechat_pay", currency: "cny",
      managed_by: "billing", status: "pending_sign", agreement_code: code, next_charge_at: nil,
      external_ref: "billing-pm-#{method.customer_id}-wechat_pay-#{method.id}",
      metadata: { "billing_owned" => true, "billing_authorization_context" => {
        "merchant_account_id" => account.id, "provider" => "wechat_pay", "merchant_id" => account.merchant_id, "mode" => account.mode
      } })
    method.update!(payments_subscription: mandate, authorization_reference: code)
    allow(Payments::Gateway).to receive(:query_agreement).and_return(
      state: :signed, contract_id: "WxQ1", openid: "oQuery", plan_id: "123", contract_code: code, raw: {}
    )

    expect(Billing::PaymentAuthorization.confirm!(payment_method: method).status).to eq(:active)
    expect(mandate.reload.psp_agreement_id).to eq("WxQ1")
    expect(mandate.metadata["openid"]).to eq("oQuery")
  end

  it "revokes a signed agreement through cancel_subscription" do
    aggregate = billing_aggregate(currency: "CNY")
    account = enable_wechat_recurring(aggregate)
    method = create(:billing_payment_method, :wechat_pay, customer: aggregate.fetch(:tenant), merchant_account: account)
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "wechat_pay", currency: "cny",
      managed_by: "billing", psp_agreement_id: "WxLive",
      external_ref: "billing-pm-#{method.customer_id}-wechat_pay-#{method.id}")
    method.update!(payments_subscription: mandate)
    allow(Payments::Gateway).to receive(:cancel_subscription).and_return(status: :cancelled)
    described_class.new(method).revoke
    expect(Payments::Gateway).to have_received(:cancel_subscription).with(hash_including(
      subscription: mandate, merchant_account: account
    ))
  end

  it "raises when billing tries to start a standalone WeChat setup" do
    aggregate = billing_aggregate(currency: "CNY")
    account = enable_wechat_recurring(aggregate)
    method = create(:billing_payment_method, :wechat_pay, customer: aggregate.fetch(:tenant), merchant_account: account)
    expect { described_class.new(method).setup(return_url: "https://example.test") }.to raise_error(ArgumentError, /signs during a payment/)
  end
end
