# frozen_string_literal: true

require "rails_helper"
require_relative "recurring_helpers"

RSpec.describe "WeChat Pay member recurring journey", type: :request do
  include PaymentsRecurringHelpers

  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer, password: "password123") }
  let(:member) { create(:user, :member, customer: customer) }
  let(:admin_index) { "/#{customer.id}/admin/modules/payments/subscriptions" }
  let(:member_index) { "/#{customer.id}/member/payments/subscriptions" }
  let(:contract_id) { "Wx15463511252015071056489715" }
  let(:payer_openid) { "oUpF8uMuAJO_M2pxb1Q9zNjWeS6o" }

  def wechat_account
    @wechat_account ||= enable_wechat_recurring!(customer, merchant_id: "wx_member_#{customer.id}")
  end

  def signed_at
    Time.zone.parse("2026-12-16 10:00:00")
  end

  def create_pending_sign_subscription!
    wechat_account
    enable_payment_module!(customer)
    sign_in admin
    post admin_index, params: {
      subscription: {
        user_id: member.id, provider: "wechat_pay", plan_name: "wechat-gold",
        amount: "20.00", currency: "cny", cycle: "monthly"
      }
    }
    expect(response).to redirect_to(%r{/admin/modules/payments/subscriptions/\d+\z})
    Payments::Subscription.unscoped_by_tenant.payments_managed.find(response.redirect_url[/\d+\z/])
  end

  def tenant_subscription
    Payments::Subscription.unscoped_by_tenant.payments_managed.find_by!(customer_id: customer.id)
  end

  def stub_contractorder
    box = {}
    stub_wechat_v2("/pay/contractorder", wechat_v2_success(
      "contract_result_code" => "SUCCESS", "appid" => wechat_account.credential(:appid),
      "mch_id" => wechat_account.merchant_id, "prepay_id" => "wx_prepay_1",
      "trade_type" => "NATIVE", "code_url" => "weixin://wxpay/bizpayurl?pr=test"
    )) { |req| box[:req] = req; true }
    box
  end

  def member_sign!(subscription)
    box = stub_contractorder
    sign_out admin
    sign_in member
    post "#{member_index}/#{subscription.id}/signature", headers: { "User-Agent" => "Mozilla/5.0" }
    [box[:req], subscription.reload]
  end

  def first_period_payment(subscription)
    Payments::Payment.unscoped_by_tenant.find_by!(
      customer_id: customer.id, provider: "wechat_pay", user_id: member.id
    )
  end

  def payment_notice_params(payment, result_code: "SUCCESS", err_code: nil, extra: {})
    params = {
      "return_code" => "SUCCESS", "result_code" => result_code,
      "appid" => wechat_account.credential(:appid), "mch_id" => wechat_account.merchant_id,
      "out_trade_no" => payment.out_trade_no, "transaction_id" => "TX-#{payment.out_trade_no}",
      "total_fee" => "2000", "fee_type" => "CNY", "time_end" => "20261216100000",
      "nonce_str" => "notice-nonce"
    }
    params["err_code"] = err_code if err_code
    params.merge(extra)
  end

  def add_notice_params(subscription, extra: {})
    {
      "return_code" => "SUCCESS", "result_code" => "SUCCESS",
      "appid" => wechat_account.credential(:appid), "mch_id" => wechat_account.merchant_id,
      "change_type" => "ADD", "contract_code" => subscription.agreement_code,
      "contract_id" => contract_id, "plan_id" => wechat_account.credential(:papay_plan_id),
      "openid" => payer_openid, "operate_time" => signed_at.iso8601, "nonce_str" => "add-nonce"
    }.merge(extra)
  end

  def stub_pappayapply
    box = {}
    stub_wechat_v2("/pay/pappayapply", wechat_v2_success(
      "appid" => wechat_account.credential(:appid), "mch_id" => wechat_account.merchant_id
    )) { |req| box[:req] = req; true }
    box
  end

  before { Current.customer = customer }
  after { Current.reset }

  it "signs, settles period 1, activates, papays the next cycle, and advances after SUCCESS" do
    travel_to signed_at do
      sub = create_pending_sign_subscription!
      expect(sub).to have_attributes(status: "pending_sign", provider: "wechat_pay",
                                     currency: "cny", cycle: "monthly", user_id: member.id)
      expect(sub.agreement_code).to match(/\Aac[0-9A-Za-z]{30}\z/)

      captured, = member_sign!(sub)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("data-controller=\"payments--qr-poll\"")
      posted = Payments::Gateways::WechatPay::ProtocolV2.parse(captured.body)
      expect(posted).to include(
        "contract_code" => sub.agreement_code,
        "plan_id" => wechat_account.credential(:papay_plan_id),
        "trade_type" => "NATIVE", "total_fee" => "2000"
      )
      expect(posted["request_serial"]).to be_present
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)

      payment = first_period_payment(sub)
      expect(response.body).to include(payment.out_trade_no)

      post_wechat_notice(payment_notice_params(payment))
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(payment.reload.status).to eq("succeeded")

      post_wechat_notice(add_notice_params(sub))
      expect_wechat_success_ack
      perform_enqueued_jobs
      sub.reload
      expect(sub.status).to eq("active")
      expect(sub.psp_agreement_id).to eq(contract_id)
      expect(sub.next_charge_at).to eq(signed_at + 1.month)
      expect(sub.metadata["payer_ref"]).to eq(payer_openid)
    end

    sub = tenant_subscription
    period_anchor = sub.next_charge_at
    pappay_box = nil

    travel_to period_anchor do
      pappay_box = stub_pappayapply
      Payments::Cron::ChargeDueSubscriptions.perform
      posted = Payments::Gateways::WechatPay::ProtocolV2.parse(pappay_box[:req].body)
      expect(posted).to include(
        "contract_id" => contract_id, "trade_type" => "PAP", "fee_type" => "CNY"
      )
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)
      renewal = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "wechat_pay")
                                 .where.not(id: first_period_payment(sub).id).sole
      expect(renewal.status).to eq("pending")
      expect(sub.reload.status).to eq("active")
      expect(sub.next_charge_at).to eq(period_anchor)
    end

    travel_to period_anchor + 5.minutes do
      Payments::Cron::ChargeDueSubscriptions.perform
      expect(a_request(:post, "#{wechat_host}/pay/pappayapply")).to have_been_made.once
    end

    renewal = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "wechat_pay",
                                                         status: "pending").sole
    post_wechat_notice(payment_notice_params(renewal))
    expect_wechat_success_ack
    perform_enqueued_jobs
    expect(renewal.reload.status).to eq("succeeded")

    travel_to period_anchor + 10.minutes do
      Payments::Cron::ChargeDueSubscriptions.perform
      expect(a_request(:post, "#{wechat_host}/pay/pappayapply")).to have_been_made.once
      expect(sub.reload.next_charge_at).to eq(period_anchor + 1.month)
    end
  end

  it "retries a SYSTEMERROR deduction with a new out_trade_no" do
    travel_to signed_at do
      sub = create_pending_sign_subscription!
      member_sign!(sub)
      post_wechat_notice(payment_notice_params(first_period_payment(sub)))
      perform_enqueued_jobs
      post_wechat_notice(add_notice_params(sub))
      perform_enqueued_jobs
    end

    sub = tenant_subscription
    period_anchor = sub.next_charge_at
    first_out_trade_no = nil

    travel_to period_anchor do
      stub_pappayapply
      Payments::Cron::ChargeDueSubscriptions.perform
      renewal = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "wechat_pay")
                                 .where("out_trade_no LIKE ?", "sb%").sole
      first_out_trade_no = renewal.out_trade_no
      stub_wechat_v2("/pay/orderquery", wechat_v2_success(
        "trade_state" => "NOTPAY", "out_trade_no" => first_out_trade_no,
        "total_fee" => "2000", "fee_type" => "CNY"
      ))
      stub_wechat_v2("/pay/closeorder", wechat_v2_success("out_trade_no" => first_out_trade_no))
      post_wechat_notice(payment_notice_params(renewal, result_code: "FAIL", err_code: "SYSTEMERROR"))
      expect_wechat_success_ack
      perform_enqueued_jobs
      expect(a_request(:post, "#{wechat_host}/pay/orderquery")).to have_been_made
      expect(a_request(:post, "#{wechat_host}/pay/closeorder")).to have_been_made
      expect(renewal.reload.status).to eq("failed")
      expect(renewal.failure_reason).to eq("retryable:SYSTEMERROR")
    end

    travel_to period_anchor + 1.minute do
      stub_pappayapply
      Payments::Cron::ChargeDueSubscriptions.perform
      retry_payment = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "wechat_pay")
                                       .where("out_trade_no LIKE ?", "sb%")
                                       .where.not(out_trade_no: first_out_trade_no).sole
      expect(retry_payment.out_trade_no).not_to eq(first_out_trade_no)
      expect(retry_payment.status).to eq("pending")
      expect(sub.reload.status).to eq("active")
    end
  end

  it "pauses the subscription when orderquery reports PAYERROR after 30 minutes" do
    travel_to signed_at do
      sub = create_pending_sign_subscription!
      member_sign!(sub)
      post_wechat_notice(payment_notice_params(first_period_payment(sub)))
      perform_enqueued_jobs
      post_wechat_notice(add_notice_params(sub))
      perform_enqueued_jobs
    end

    sub = tenant_subscription
    period_anchor = sub.next_charge_at

    travel_to period_anchor do
      stub_pappayapply
      Payments::Cron::ChargeDueSubscriptions.perform
    end

    renewal = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "wechat_pay")
                               .where("out_trade_no LIKE ?", "sb%").sole

    travel_to period_anchor + Payments::Cron::ChargeDueSubscriptions::AGREEMENT_QUERY_AFTER + 1.minute do
      stub_wechat_v2("/pay/orderquery", wechat_v2_success(
        "trade_state" => "PAYERROR", "out_trade_no" => renewal.out_trade_no,
        "total_fee" => "2000", "fee_type" => "CNY"
      ))
      Payments::Cron::ChargeDueSubscriptions.perform
      expect(renewal.reload.status).to eq("failed")
      expect(renewal.failure_reason.to_s).not_to start_with("retryable:")
      expect(sub.reload.status).to eq("paused")
      expect(a_request(:post, "#{wechat_host}/pay/pappayapply")).to have_been_made.once
    end
  end
end
