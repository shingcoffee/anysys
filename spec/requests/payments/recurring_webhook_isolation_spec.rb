# frozen_string_literal: true

require "rails_helper"
require_relative "recurring_helpers"

RSpec.describe "WeChat/PayPal recurring webhook replay and tenant isolation", type: :request do
  include PaymentsRecurringHelpers

  let(:customer_a) { create(:customer) }
  let(:customer_b) { create(:customer) }
  let(:member_a) { create(:user, :member, customer: customer_a) }
  let(:member_b) { create(:user, :member, customer: customer_b) }

  before do
    enable_payment_module!(customer_a)
    enable_payment_module!(customer_b)
  end

  after { Current.reset }

  def seed_wechat_subscription(customer, user, merchant_id:, plan_id:, agreement_code:, out_trade_no:)
    Current.customer = customer
    account = enable_wechat_recurring!(customer, merchant_id: merchant_id, plan_id: plan_id, appid: "wx#{merchant_id}")
    sub = create(:payment_subscription, customer: customer, user: user, provider: "wechat_pay",
                 currency: "cny", cycle: "monthly", status: "pending_sign",
                 agreement_code: agreement_code, plan_name: "gold", amount: 20.00)
    order = create(:payment_order, customer: customer, currency: "CNY", subject: "gold",
                   amount: 20.00, external_ref: "sub-#{sub.id}-#{Date.today}")
    payment = create(:payment, customer: customer, payment_order: order, user_id: user.id,
                     provider: "wechat_pay", flow: "qr", out_trade_no: out_trade_no, amount: 20.00,
                     status: "pending")
    Payments::Activities::PrepareAttempt.call(customer: customer, order: order, payment: payment,
                                              operation: "sign_with_payment",
                                              attributes: { subscription_id: sub.id, agreement_code: agreement_code })
    [account, sub, payment]
  end

  describe "V2 notice replay / event_id dedup" do
    it "processes the same ADD and deduction notices once and still acks SUCCESS XML" do
      account, sub, payment = seed_wechat_subscription(
        customer_a, member_a, merchant_id: "wx_replay_a", plan_id: "123",
        agreement_code: "acReplayCode0000000000000000001", out_trade_no: "as-replay-1"
      )
      add = {
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id,
        "change_type" => "ADD", "contract_code" => sub.agreement_code,
        "contract_id" => "WxReplayContract", "plan_id" => "123",
        "openid" => "oReplay", "operate_time" => Time.current.iso8601, "nonce_str" => "add"
      }
      pay = {
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account.credential(:appid), "mch_id" => account.merchant_id,
        "out_trade_no" => payment.out_trade_no, "transaction_id" => "TX-REPLAY",
        "total_fee" => "2000", "fee_type" => "CNY", "time_end" => "20261216100000", "nonce_str" => "pay"
      }

      post_wechat_notice(add)
      expect_wechat_success_ack
      expect {
        post_wechat_notice(add)
        expect_wechat_success_ack
      }.not_to have_enqueued_job(Payments::ProcessWebhookEventJob)
      perform_enqueued_jobs
      expect(Payments::WebhookEvent.where(provider: "wechat_pay", psp_event_id: "v2:contract:wx_replay_a:WxReplayContract:ADD").count).to eq(1)
      expect(sub.reload.status).to eq("active")

      post_wechat_notice(pay)
      expect_wechat_success_ack
      expect {
        post_wechat_notice(pay)
        expect_wechat_success_ack
      }.not_to have_enqueued_job(Payments::ProcessWebhookEventJob)
      perform_enqueued_jobs
      expect(Payments::WebhookEvent.where(provider: "wechat_pay", psp_event_id: "v2:pay:wx_replay_a:as-replay-1:SUCCESS:").count).to eq(1)
      expect(payment.reload.status).to eq("succeeded")
    end
  end

  describe "cross-tenant forgery" do
    it "does not apply tenant A's signed notice that names tenant B's contract or trade" do
      account_a, sub_a, payment_a = seed_wechat_subscription(
        customer_a, member_a, merchant_id: "wx_forge_a", plan_id: "111",
        agreement_code: "acTenantACode000000000000000001", out_trade_no: "as-a-1"
      )
      _account_b, sub_b, payment_b = seed_wechat_subscription(
        customer_b, member_b, merchant_id: "wx_forge_b", plan_id: "222",
        agreement_code: "acTenantBCode000000000000000001", out_trade_no: "as-b-1"
      )

      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account_a.credential(:appid), "mch_id" => account_a.merchant_id,
        "change_type" => "ADD", "contract_code" => sub_b.agreement_code,
        "contract_id" => "WxStolen", "plan_id" => "111",
        "openid" => "oForged", "operate_time" => Time.current.iso8601, "nonce_str" => "x"
      }, key: api_key_v2)
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(sub_b.reload.status).to eq("pending_sign")
      expect(sub_a.reload.status).to eq("pending_sign")

      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account_a.credential(:appid), "mch_id" => account_a.merchant_id,
        "out_trade_no" => payment_b.out_trade_no, "transaction_id" => "TX-FORGED",
        "total_fee" => "2000", "fee_type" => "CNY", "time_end" => "20261216100000", "nonce_str" => "y"
      }, key: api_key_v2)
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(payment_b.reload.status).to eq("pending")
      expect(payment_a.reload.status).to eq("pending")
    end

    it "rejects a WeChat notice whose plan_id differs from the account papay_plan_id" do
      account_a, sub_a, = seed_wechat_subscription(
        customer_a, member_a, merchant_id: "wx_plan_a", plan_id: "111",
        agreement_code: "acPlanMismatch00000000000000001", out_trade_no: "as-plan-1"
      )

      post_wechat_notice({
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account_a.credential(:appid), "mch_id" => account_a.merchant_id,
        "change_type" => "ADD", "contract_code" => sub_a.agreement_code,
        "contract_id" => "WxWrongPlan", "plan_id" => "999",
        "openid" => "oX", "operate_time" => Time.current.iso8601, "nonce_str" => "z"
      }, key: api_key_v2)
      expect(response).to have_http_status(:bad_request)
      expect(sub_a.reload.status).to eq("pending_sign")
    end

    it "rejects a WeChat notice with a bad signature and leaves state unchanged" do
      account_a, sub_a, payment_a = seed_wechat_subscription(
        customer_a, member_a, merchant_id: "wx_bad_sig", plan_id: "111",
        agreement_code: "acBadSignature00000000000000001", out_trade_no: "as-bad-1"
      )
      xml = Payments::Gateways::WechatPay::ProtocolV2.to_xml(
        "return_code" => "SUCCESS", "result_code" => "SUCCESS",
        "appid" => account_a.credential(:appid), "mch_id" => account_a.merchant_id,
        "change_type" => "ADD", "contract_code" => sub_a.agreement_code,
        "contract_id" => "WxBad", "plan_id" => "111", "sign" => "0" * 32, "nonce_str" => "bad"
      )
      post "/payments/webhooks/wechat_pay", params: xml, headers: { "Content-Type" => "application/xml" }
      expect(response).to have_http_status(:bad_request)
      expect(sub_a.reload.status).to eq("pending_sign")
      expect(payment_a.reload.status).to eq("pending")
    end

    it "does not remove tenant B's PayPal method when a VAULT deletion is verified as tenant A" do
      Current.customer = customer_a
      enable_paypal_recurring!(customer_a, merchant_id: "PP-A-#{customer_a.id}", webhook_id: "wh_a")
      method_a = create(:payment_method, customer: customer_a, user: member_a, provider: "paypal",
                        brand: "paypal", psp_payment_method_id: "tok_a_only", last4: nil)
      Current.customer = customer_b
      enable_paypal_recurring!(customer_b, merchant_id: "PP-B-#{customer_b.id}", webhook_id: "wh_b")
      method_b = create(:payment_method, customer: customer_b, user: member_b, provider: "paypal",
                        brand: "paypal", psp_payment_method_id: "tok_b_named", last4: nil)
      sub_b = create(:payment_subscription, customer: customer_b, user: member_b, provider: "paypal",
                     payment_method: method_b, status: "active", currency: "usd")

      stub_paypal_oauth
      stub_request(:post, "#{paypal_sandbox}/v1/notifications/verify-webhook-signature")
        .to_return { |req|
          webhook_id = JSON.parse(req.body)["webhook_id"]
          { status: 200, body: { verification_status: webhook_id == "wh_a" ? "SUCCESS" : "FAILURE" }.to_json,
            headers: { "Content-Type" => "application/json" } }
        }
      post_paypal_webhook(
        "id" => "WH-FORGE-1",
        "event_type" => "VAULT.PAYMENT-TOKEN.DELETED",
        "resource" => { "id" => method_b.psp_payment_method_id }
      )
      expect(response).to have_http_status(:bad_request)
      expect(method_a.reload.status).to eq("active")
      expect(method_b.reload.status).to eq("active")
      expect(sub_b.reload.status).to eq("active")
    end
  end
end
