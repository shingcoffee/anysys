# frozen_string_literal: true

require "rails_helper"
require_relative "recurring_helpers"

RSpec.describe "PayPal member recurring journey", type: :request do
  include PaymentsRecurringHelpers

  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer, password: "password123") }
  let(:member) { create(:user, :member, customer: customer) }
  let(:methods_path) { "/#{customer.id}/member/payments/payment_methods" }
  let(:admin_index) { "/#{customer.id}/admin/modules/payments/subscriptions" }
  let(:approve_url) { "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=SETUP-MEM" }
  let(:setup_id) { "SETUP-MEM-1" }
  let(:token_id) { "tok_paypal_member_1" }

  def paypal_account
    @paypal_account ||= enable_paypal_recurring!(customer, merchant_id: "PP-MEM-#{customer.id}")
  end

  before do
    Current.customer = customer
    enable_payment_module!(customer)
    paypal_account
    stub_paypal_oauth
  end

  after { Current.reset }

  def stub_setup_tokens
    box = {}
    stub_request(:post, "#{paypal_sandbox}/v3/vault/setup-tokens")
      .with { |req| box[:req] = req; true }
      .to_return(status: 201, body: {
        id: setup_id,
        customer: { id: "customer_paypal_mem" },
        status: "PAYER_ACTION_REQUIRED",
        links: [
          { rel: "self", href: "#{paypal_sandbox}/v3/vault/setup-tokens/#{setup_id}" },
          { rel: "approve", href: approve_url }
        ]
      }.to_json, headers: { "Content-Type" => "application/json" })
    box
  end

  it "vaults a PayPal wallet, charges the first cycle via Orders v2 MIT, then cancels on token deletion" do
    freeze_time do
      box = stub_setup_tokens
      sign_in member
      post "#{methods_path}/wallet", params: { provider: "paypal" }
      expect(response).to redirect_to(approve_url)

      body = JSON.parse(box[:req].body)
      paypal = body.fetch("payment_source").fetch("paypal")
      expect(paypal).to include(
        "usage_type" => "MERCHANT",
        "customer_type" => "CONSUMER",
        "usage_pattern" => "SUBSCRIPTION_PREPAID",
        "permit_multiple_payment_tokens" => false
      )
      context = paypal.fetch("experience_context")
      expect(context["shipping_preference"]).to eq("NO_SHIPPING")
      expect(context["return_url"]).to include("#{methods_path}/wallet_return")
      expect(context["return_url"]).to include("provider=paypal")
      expect(context["cancel_url"]).to end_with(methods_path)

      pending = Payments::PaymentMethod.unscoped_by_tenant.where(
        customer_id: customer.id, user_id: member.id, provider: "paypal"
      ).pending.sole
      stub_request(:get, "#{paypal_sandbox}/v3/vault/setup-tokens/#{setup_id}")
        .to_return(status: 200, body: {
          id: setup_id, status: "APPROVED", customer: { id: "customer_paypal_mem" }
        }.to_json)
      stub_request(:post, "#{paypal_sandbox}/v3/vault/payment-tokens")
        .to_return(status: 201, body: {
          id: token_id, customer: { id: "customer_paypal_mem" }
        }.to_json)

      get "#{methods_path}/#{pending.id}/wallet_return"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(Payments::Gateways::Paypal.display_name)
      method = pending.reload
      expect(method).to be_chargeable
      expect(method.brand).to eq("paypal")
      expect(method.last4).to be_nil
      expect(method.psp_payment_method_id).to eq(token_id)

      sign_out member
      sign_in admin
      post admin_index, params: {
        subscription: {
          user_id: member.id, provider: "paypal", plan_name: "paypal-gold",
          amount: "9.99", currency: "usd", cycle: "monthly", payment_method_id: method.id
        }
      }
      expect(response).to redirect_to(%r{/admin/modules/payments/subscriptions/\d+\z})
      sub = Payments::Subscription.unscoped_by_tenant.payments_managed.find_by!(customer_id: customer.id)
      expect(sub.status).to eq("active")
      expect(sub.next_charge_at).to be_within(1.second).of(Time.current)
      expect(sub.payment_method_id).to eq(method.id)

      order_captured = nil
      stub_request(:post, "#{paypal_sandbox}/v2/checkout/orders")
        .with { |req| order_captured = req; true }
        .to_return(status: 201, body: completed_paypal_order(capture_id: "CAP-MEM-1", amount: "9.99").to_json,
                   headers: { "Content-Type" => "application/json" })

      Payments::Cron::ChargeDueSubscriptions.perform
      order_body = JSON.parse(order_captured.body)
      expect(order_body.dig("payment_source", "paypal", "vault_id")).to eq(token_id)
      expect(order_body.dig("payment_source", "paypal", "stored_credential")).to eq(
        "payment_initiator" => "MERCHANT",
        "usage" => "SUBSEQUENT",
        "usage_pattern" => "SUBSCRIPTION_PREPAID"
      )
      payment = Payments::Payment.unscoped_by_tenant.where(customer_id: customer.id, provider: "paypal").sole
      expect(order_captured.headers["PayPal-Request-Id"] || order_captured.headers["Paypal-Request-Id"])
        .to eq(payment.out_trade_no)
      expect(payment.status).to eq("succeeded")
      expect(sub.reload.next_charge_at).to be_within(1.second).of(Time.current + 1.month)

      stub_paypal_verify
      post_paypal_webhook(
        "id" => "WH-VAULT-DEL-1",
        "event_type" => "VAULT.PAYMENT-TOKEN.DELETED",
        "resource" => { "id" => token_id }
      )
      expect(response).to have_http_status(:ok)
      perform_enqueued_jobs
      expect(method.reload.status).to eq("removed")
      expect(sub.reload.status).to eq("cancelled")
    end
  end
end
