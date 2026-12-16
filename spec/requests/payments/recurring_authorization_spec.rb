# frozen_string_literal: true

require "rails_helper"
require_relative "recurring_helpers"

RSpec.describe "Recurring payments authorization sweep", type: :request do
  include PaymentsRecurringHelpers

  let(:customer) { create(:customer) }
  let(:other_customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:member) { create(:user, :member, customer: customer) }
  let(:other_member) { create(:user, :member, customer: customer) }
  let(:other_admin) { create(:user, :admin, customer: other_customer) }
  let(:owner) { find_or_create_platform_owner }
  let(:admin_index) { "/#{customer.id}/admin/modules/payments/subscriptions" }
  let(:member_methods) { "/#{customer.id}/member/payments/payment_methods" }
  let(:member_subs) { "/#{customer.id}/member/payments/subscriptions" }

  def denied_admin
    satisfy { |status| [302, 403, 404].include?(status) && status != 200 }
  end

  def sign_in_redirect
    "/auth/sign_in"
  end

  before do
    Current.customer = customer
    enable_payment_module!(customer)
    enable_payment_module!(other_customer)
    enable_wechat_recurring!(customer, merchant_id: "wx_auth_#{customer.id}")
    enable_paypal_recurring!(customer, merchant_id: "PP-AUTH-#{customer.id}")
  end

  after { Current.reset }

  def wechat_sub(user:)
    create(:payment_subscription, customer: customer, user: user, provider: "wechat_pay",
           currency: "cny", cycle: "monthly", status: "pending_sign",
           agreement_code: Payments::Subscription.generate_agreement_code,
           plan_name: "auth-plan", amount: 20.00)
  end

  def paypal_method(user:)
    create(:payment_method, customer: customer, user: user, provider: "paypal", brand: "paypal",
           psp_payment_method_id: "pending:setup_#{user.id}", last4: nil)
  end

  def token_sub(user:, payment_method:)
    create(:payment_subscription, customer: customer, user: user, provider: "paypal",
           payment_method: payment_method, status: "active", currency: "usd",
           plan_name: "auth-paypal", amount: 9.99)
  end

  describe "admin subscriptions" do
    let!(:owned) { wechat_sub(user: member) }

    {
      "GET index" => ->(ctx) { ctx.get ctx.admin_index },
      "GET new" => ->(ctx) { ctx.get "#{ctx.admin_index}/new" },
      "GET show" => ->(ctx) { ctx.get "#{ctx.admin_index}/#{ctx.owned.id}" }
    }.each do |label, request|
      it "lets same-tenant admin and owner #{label}, and denies anonymous/member/cross-tenant admin" do
        request.call(self)
        expect(response).to redirect_to(sign_in_redirect)

        sign_in member
        request.call(self)
        expect(response.status).to denied_admin

        sign_out member
        sign_in other_admin
        request.call(self)
        expect(response.status).to denied_admin
        expect(response.status).not_to eq(200)

        sign_out other_admin
        sign_in admin
        request.call(self)
        expect(response).to have_http_status(:ok)

        sign_out admin
        sign_in owner
        request.call(self)
        expect(response).to have_http_status(:ok)
      end
    end

    it "guards POST create" do
      enrollee = create(:user, :member, customer: customer)
      params = {
        subscription: {
          user_id: enrollee.id, provider: "wechat_pay", plan_name: "created",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      post admin_index, params: params
      expect(response).to redirect_to(sign_in_redirect)

      sign_in member
      post admin_index, params: params
      expect(response.status).to denied_admin
      expect(Payments::Subscription.unscoped_by_tenant.where(plan_name: "created")).to be_empty

      sign_out member
      sign_in other_admin
      post admin_index, params: params
      expect(response.status).to denied_admin
      expect(Payments::Subscription.unscoped_by_tenant.where(plan_name: "created")).to be_empty

      sign_out other_admin
      sign_in admin
      post admin_index, params: params
      expect(response).to have_http_status(:found)
      created = Payments::Subscription.unscoped_by_tenant.find_by!(plan_name: "created")
      expect(created.customer_id).to eq(customer.id)

      sign_out admin
      owner_enrollee = create(:user, :member, customer: customer)
      sign_in owner
      post admin_index, params: {
        subscription: {
          user_id: owner_enrollee.id, provider: "wechat_pay", plan_name: "owner-created",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      expect([302, 422]).to include(response.status)
    end

    it "guards POST cancellation" do
      path = "#{admin_index}/#{owned.id}/cancellation"
      post path
      expect(response).to redirect_to(sign_in_redirect)
      expect(owned.reload.status).to eq("pending_sign")

      sign_in member
      post path
      expect(response.status).to denied_admin
      expect(owned.reload.status).to eq("pending_sign")

      sign_out member
      sign_in other_admin
      post path
      expect(response.status).to denied_admin
      expect(owned.reload.status).to eq("pending_sign")

      sign_out other_admin
      sign_in admin
      post path
      expect(response).to have_http_status(:found)
      expect(owned.reload.status).to eq("cancelled")
    end
  end

  describe "member PayPal vault and WeChat signature" do
    let!(:own_paypal) { paypal_method(user: member) }
    let!(:their_paypal) { paypal_method(user: other_member) }
    let!(:own_sub) { wechat_sub(user: member) }
    let!(:their_sub) { wechat_sub(user: other_member) }

    def member_denied
      satisfy { |status| [302, 403, 404].include?(status) }
    end

    {
      "POST wallet" => ->(ctx) { ctx.post "#{ctx.member_methods}/wallet", params: { provider: "paypal" } },
      "GET collection wallet_return" => ->(ctx) { ctx.get "#{ctx.member_methods}/wallet_return", params: { provider: "paypal" } },
      "GET member wallet_return" => ->(ctx) { ctx.get "#{ctx.member_methods}/#{ctx.own_paypal.id}/wallet_return" },
      "POST confirmation" => ->(ctx) { ctx.post "#{ctx.member_methods}/#{ctx.own_paypal.id}/confirmation" },
      "POST signature" => ->(ctx) { ctx.post "#{ctx.member_subs}/#{ctx.own_sub.id}/signature" }
    }.each do |label, request|
      it "denies anonymous, same-tenant admin, cross-tenant admin, and owner for #{label}" do
        request.call(self)
        expect(response).to redirect_to(sign_in_redirect)

        sign_in admin
        request.call(self)
        expect(response).to redirect_to("/#{customer.id}/admin/assistant")

        sign_out admin
        sign_in other_admin
        request.call(self)
        expect(response.status).to member_denied
        expect(response.status).not_to eq(200)

        sign_out other_admin
        sign_in owner
        request.call(self)
        expect(response.status).to member_denied
        expect(response.status).not_to eq(200)
      end
    end

    it "lets the owning member hit wallet vault routes and refuses another member's records" do
      stub_paypal_oauth
      stub_request(:post, "#{paypal_sandbox}/v3/vault/setup-tokens")
        .to_return(status: 201, body: {
          id: "SETUP-AUTH", customer: { id: "cus_auth" },
          links: [{ rel: "approve", href: "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=x" }]
        }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:get, %r{#{Regexp.escape(paypal_sandbox)}/v3/vault/setup-tokens/})
        .to_return(status: 200, body: { id: "setup", status: "PAYER_ACTION_REQUIRED", customer: { id: "cus_auth" } }.to_json)

      sign_in member
      post "#{member_methods}/wallet", params: { provider: "paypal" }
      expect(response).to have_http_status(:found)

      get "#{member_methods}/#{own_paypal.id}/wallet_return"
      expect(response).to have_http_status(:ok).or have_http_status(:found)

      post "#{member_methods}/#{own_paypal.id}/confirmation"
      expect(response).to have_http_status(:ok).or have_http_status(:found)

      get "#{member_methods}/#{their_paypal.id}/wallet_return"
      expect(response).to have_http_status(:not_found)

      post "#{member_methods}/#{their_paypal.id}/confirmation"
      expect(response).to have_http_status(:not_found)
    end

    it "lets the owning member sign and 404s another member's subscription" do
      stub_wechat_v2("/pay/contractorder", wechat_v2_success(
        "contract_result_code" => "SUCCESS", "code_url" => "weixin://wxpay/bizpayurl?pr=auth",
        "trade_type" => "NATIVE", "prepay_id" => "p"
      ))
      sign_in member
      post "#{member_subs}/#{own_sub.id}/signature", headers: { "User-Agent" => "Mozilla/5.0" }
      expect(response).to have_http_status(:ok)

      post "#{member_subs}/#{their_sub.id}/signature"
      expect(response).to have_http_status(:not_found)
    end
  end
end
