# frozen_string_literal: true

require "rails_helper"
require_relative "recurring_helpers"
require_relative "../../services/billing/partition_b_helpers"

RSpec.describe "Billing PayPal and WeChat recurring journeys", type: :request do
  include PaymentsRecurringHelpers
  include BillingPartitionBHelpers

  before { allow_test_root_transaction }
  after { Current.reset }

  def platform
    ensure_platform_customer
  end

  describe "PayPal billing payment method setup and MIT collection" do
    let(:approve_url) { "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=SETUP-BILL" }
    let(:setup_id) { "SETUP-BILL-1" }
    let(:token_id) { "tok_paypal_bill_1" }

    it "redirects to an allow-listed approve URL, confirms the vault, and collects via Orders v2 MIT" do
      aggregate = billing_aggregate(purpose: "renewal")
      tenant = aggregate.fetch(:tenant)
      admin = aggregate.fetch(:actor)
      invoice = aggregate.fetch(:invoice)
      aggregate.fetch(:method).update!(is_default: false)
      account = enable_paypal_recurring!(platform, merchant_id: "PP-BILL-#{platform.id}")
      allow(Billing::AvailableProviders).to receive(:call).and_call_original
      host! "www.example.com"
      stub_paypal_oauth

      captured = {}
      stub_request(:post, "#{paypal_sandbox}/v3/vault/setup-tokens")
        .with { |req| captured[:req] = req; true }
        .to_return(status: 201, body: {
          id: setup_id,
          customer: { id: "customer_paypal_bill" },
          status: "PAYER_ACTION_REQUIRED",
          links: [{ rel: "approve", href: approve_url }]
        }.to_json, headers: { "Content-Type" => "application/json" })

      sign_in admin
      request_key = SecureRandom.uuid
      post admin_settings_billing_payment_methods_path(tenant.id), params: {
        billing_payment_method: { request_key: request_key, provider: "paypal" }
      }
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(approve_url)
      body = JSON.parse(captured[:req].body)
      expect(body.dig("payment_source", "paypal", "usage_pattern")).to eq("SUBSCRIPTION_PREPAID")
      expect(body.dig("payment_source", "paypal", "experience_context", "shipping_preference")).to eq("NO_SHIPPING")

      method = Billing::PaymentMethod.unscoped_by_tenant.find_by!(customer_id: tenant.id, request_key: request_key)
      expect(method.authorization_reference).to eq(setup_id)

      get authorization_admin_settings_billing_payment_method_path(tenant.id, method)
      expect(response).to have_http_status(:ok)
      expect(method.reload.status).to eq("pending")

      stub_request(:get, "#{paypal_sandbox}/v3/vault/setup-tokens/#{setup_id}")
        .to_return(status: 200, body: {
          id: setup_id, status: "APPROVED", customer: { id: "customer_paypal_bill" }
        }.to_json)
      stub_request(:post, "#{paypal_sandbox}/v3/vault/payment-tokens")
        .to_return(status: 201, body: {
          id: token_id, customer: { id: "customer_paypal_bill" }
        }.to_json)

      post confirmation_admin_settings_billing_payment_method_path(tenant.id, method)
      expect(response).to have_http_status(:see_other)
      expect(method.reload).to be_active
      token = method.payments_subscription.payment_method
      expect(token).to be_chargeable
      expect(token.brand).to eq("paypal")
      expect(token.last4).to be_nil

      order_captured = nil
      stub_request(:post, "#{paypal_sandbox}/v2/checkout/orders")
        .with { |req| order_captured = req; true }
        .to_return(status: 201, body: completed_paypal_order(
          capture_id: "CAP-BILL-1", amount: format("%.2f", invoice.total_cents / 100.0)
        ).to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:get, %r{#{Regexp.escape(paypal_sandbox)}/v2/checkout/orders/})
        .to_return(status: 200, body: completed_paypal_order(
          capture_id: "CAP-BILL-1", amount: format("%.2f", invoice.total_cents / 100.0)
        ).to_json)

      collected = Billing::Collector.collect(invoice.reload)
      expect(collected.status).to eq(:succeeded)
      attempt = invoice.collection_attempts.sole
      expect(attempt.payment_method).to eq(method)
      expect(attempt.payment.attempt_context["operation"]).to eq("billing_collection")
      order_body = JSON.parse(order_captured.body)
      expect(order_body.dig("payment_source", "paypal", "vault_id")).to eq(token_id)
      expect(order_body.dig("payment_source", "paypal", "stored_credential")).to include(
        "payment_initiator" => "MERCHANT",
        "usage" => "SUBSEQUENT",
        "usage_pattern" => "SUBSCRIPTION_PREPAID"
      )
      expect(account.merchant_id).to eq(method.merchant_account.merchant_id)
    end
  end

  describe "WeChat Pay renew-on-invoice" do
    let(:contract_id) { "WxBillContract1" }
    let(:api_key) { api_key_v2 }

    def enable_platform_wechat
      enable_wechat_recurring!(platform, merchant_id: "wx_bill_#{platform.id}", plan_id: "123")
    end

    it "pays-and-signs, settles the invoice as one-time, activates on ADD, collects with pappayapply, then revokes" do
      aggregate = billing_aggregate(currency: "CNY")
      tenant = aggregate.fetch(:tenant)
      admin = aggregate.fetch(:actor)
      invoice = aggregate.fetch(:invoice)
      aggregate.fetch(:method).update!(is_default: false)
      account = enable_platform_wechat
      allow(Billing::AvailableProviders).to receive(:call).and_call_original
      host! "www.example.com"
      sign_in admin

      captured = {}
      stub_wechat_v2("/pay/contractorder", wechat_v2_success(
        "contract_result_code" => "SUCCESS", "appid" => account.credential(:appid),
        "mch_id" => account.merchant_id, "prepay_id" => "wx_bill_prepay",
        "trade_type" => "NATIVE", "code_url" => "weixin://wxpay/bizpayurl?pr=bill"
      ), key: api_key) { |req| captured[:req] = req; true }

      post admin_settings_billing_invoice_one_time_payment_path(tenant.id, invoice), params: {
        one_time_payment: { provider: "wechat_pay", authorize_renewal: "1" }
      }
      expect(response).to have_http_status(:ok).or have_http_status(:see_other)
      posted = Payments::Gateways::WechatPay::ProtocolV2.parse(captured[:req].body)
      expect(posted).to include("plan_id" => "123", "trade_type" => "NATIVE")
      expect(posted["contract_code"]).to match(/\Aac[0-9A-Za-z]{30}\z/)
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key)).to be(true)

      attempt = invoice.reload.collection_attempts.sole
      expect(attempt).to be_one_time
      expect(attempt.payment.attempt_context["operation"]).to eq("sign_with_payment")
      method = Billing::PaymentMethod.find(attempt.payment.attempt_context.fetch("billing_renewal_method_id"))
      expect(method.provider).to eq("wechat_pay")
      expect(method.status).to eq("pending")

      fen = Payments::Money.new(attempt.payment.amount, "CNY").smallest_unit.to_s
      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id,
        "out_trade_no" => attempt.payment.out_trade_no, "transaction_id" => "TX-BILL-1",
        "total_fee" => fen, "fee_type" => "CNY", "time_end" => "20261216100000", "nonce_str" => "n1"
      }, key: api_key)
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(attempt.payment.reload.status).to eq("succeeded")
      expect(invoice.reload).to be_paid
      expect(attempt.reload).to be_one_time

      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id,
        "change_type" => "ADD", "contract_code" => method.authorization_reference,
        "contract_id" => contract_id, "plan_id" => "123", "openid" => "oBillPayer",
        "operate_time" => Time.current.iso8601, "nonce_str" => "n2"
      }, key: api_key)
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(method.reload).to be_active
      expect(method.payments_subscription.reload.psp_agreement_id).to eq(contract_id)
      method.update!(is_default: true) unless method.is_default?

      renewal = Billing::Activities::GenerateInvoice.call(
        subscription: aggregate.fetch(:subscription).reload, purpose: "renewal",
        idempotency_key: "renewal:#{aggregate.fetch(:subscription).id}",
        period_start: aggregate.fetch(:subscription).current_period_end,
        period_end: aggregate.fetch(:subscription).current_period_end + 1.month,
        terms_snapshot: invoice.terms_snapshot
      )
      Billing::Activities::FinalizeInvoice.call(invoice: renewal)

      stub_wechat_v2("/pay/pappayapply", wechat_v2_success(
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id
      ), key: api_key)
      collected = Billing::Collector.collect(renewal)
      expect(collected.status).to eq(:pending)
      renewal_attempt = renewal.collection_attempts.sole
      expect(renewal_attempt.payment.attempt_context["operation"]).to eq("charge_subscription")
      expect(renewal_attempt.payment.status).to eq("pending")

      stub_wechat_v2("/pay/orderquery", wechat_v2_success(
        "trade_state" => "SUCCESS", "transaction_id" => "wx_pap_bill",
        "out_trade_no" => renewal_attempt.payment.out_trade_no,
        "total_fee" => Payments::Money.new(renewal_attempt.payment.amount, "CNY").smallest_unit.to_s,
        "fee_type" => "CNY", "time_end" => "20270116100000"
      ), key: api_key)
      reconciled = Billing::Collector.collect(renewal.reload, trigger: :reconcile)
      expect(reconciled.status).to eq(:succeeded)
      expect(renewal.reload).to be_paid

      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id,
        "change_type" => "DELETE", "contract_code" => method.authorization_reference,
        "contract_id" => contract_id, "plan_id" => "123", "nonce_str" => "n3"
      }, key: api_key)
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(method.reload.status).to eq("failed")
      expect(method.failure_code).to eq("authorization_revoked")
    end
  end
end
