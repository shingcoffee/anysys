# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Gateways::Paypal, "recurring" do
  subject(:gw) { described_class.new(account: account) }

  let(:account) do
    instance_double(Payments::MerchantAccount, mode: "sandbox", merchant_id: "PAYPAL_MERCHANT_ID").tap do |a|
      allow(a).to receive(:credential).with(:client_id).and_return("test_client_id")
      allow(a).to receive(:credential).with(:client_secret).and_return("test_client_secret")
      allow(a).to receive(:credential).with(:webhook_id).and_return("WH-TEST-123")
    end
  end
  let(:sandbox_base) { "https://api-m.sandbox.paypal.com" }

  before do
    stub_request(:post, "#{sandbox_base}/v1/oauth2/token")
      .to_return(
        status: 200,
        body: { access_token: "test_bearer_token", expires_in: 32400 }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def setup_token_body(reference:, return_url:, cancel_url:)
    {
      customer: { merchant_customer_id: reference },
      payment_source: {
        paypal: {
          usage_type: "MERCHANT",
          customer_type: "CONSUMER",
          usage_pattern: "SUBSCRIPTION_PREPAID",
          permit_multiple_payment_tokens: false,
          experience_context: {
            shipping_preference: "NO_SHIPPING",
            return_url: return_url,
            cancel_url: cancel_url
          }
        }
      }
    }
  end

  describe "class declarations" do
    it "declares recurring and tokenized_cards alongside the existing checkout capabilities" do
      expect(described_class.capabilities).to contain_exactly(
        :one_time, :recurring, :tokenized_cards, :refunds, :webhooks
      )
    end

    it "allows only https PayPal agreement approve URLs on port 443" do
      expect(described_class.redirect_url_allowed?("https://www.paypal.com/agreements/approve")).to be(true)
      expect(described_class.redirect_url_allowed?("https://paypal.com/agreements/approve")).to be(true)
      expect(described_class.redirect_url_allowed?("https://sandbox.paypal.com/agreements/approve")).to be(true)
      expect(described_class.redirect_url_allowed?("https://www.sandbox.paypal.com/agreements/approve")).to be(true)
      expect(described_class.redirect_url_allowed?("http://www.paypal.com/agreements/approve")).to be(false)
      expect(described_class.redirect_url_allowed?("https://evil.com/agreements/approve")).to be(false)
      expect(described_class.redirect_url_allowed?("https://user:pass@www.paypal.com/agreements/approve")).to be(false)
      expect(described_class.redirect_url_allowed?("https://www.paypal.com/checkoutnow")).to be(false)
      expect(described_class.redirect_url_allowed?("https://www.paypal.com:8443/agreements/approve")).to be(false)
    end
  end

  describe "checkout save-card stays inert" do
    it "saves wallet tokens but does not vault cards" do
      expect(described_class.vaults_cards?).to be(false)
    end

    # record_save_card_placeholder! also returns unless both
    # result[:psp_transaction_id] and result[:psp_customer_id] are present.
    it "does not return psp_customer_id or psp_transaction_id from #charge" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: { id: "ORDER-SC", status: "CREATED" }.to_json)

      result = gw.charge(
        order: instance_double(Payments::Order, amount: 20.00, currency: "usd", subject: "Order #1"),
        payment: instance_double(Payments::Payment, out_trade_no: "PP-OT-SC"),
        flow: :card, save_card: true, user: instance_double("User", id: 1)
      )

      intent_id = result[:psp_transaction_id].to_s.presence
      psp_customer_id = result[:psp_customer_id].to_s.presence
      expect(intent_id && psp_customer_id).to be_nil
      expect(described_class.capabilities).to include(:tokenized_cards)
    end
  end

  describe "#start_wallet_setup" do
    let(:reference) { "mem-ref-1" }
    let(:return_url) { "https://example.test/return" }
    let(:cancel_url) { "https://example.test/cancel" }
    let(:expected_body) { setup_token_body(reference: reference, return_url: return_url, cancel_url: cancel_url) }

    it "POSTs a PayPal Wallet setup token and returns the approve URL" do
      stub_request(:post, "#{sandbox_base}/v3/vault/setup-tokens")
        .with(
          body: expected_body.to_json,
          headers: { "PayPal-Request-Id" => "setup-#{reference}" }
        )
        .to_return(status: 201, body: {
          id: "SETUP-1",
          customer: { id: "customer_paypal_1" },
          status: "PAYER_ACTION_REQUIRED",
          links: [
            { rel: "self", href: "#{sandbox_base}/v3/vault/setup-tokens/SETUP-1" },
            { rel: "approve", href: "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=SETUP-1" }
          ]
        }.to_json)

      res = gw.start_wallet_setup(reference: reference, return_url: return_url, cancel_url: cancel_url)
      expect(res).to eq(
        setup_id: "SETUP-1",
        psp_customer_id: "customer_paypal_1",
        approve_url: "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=SETUP-1"
      )
    end

    it "raises ApiError when the approve link is missing" do
      stub_request(:post, "#{sandbox_base}/v3/vault/setup-tokens")
        .with(headers: { "PayPal-Request-Id" => "setup-#{reference}" })
        .to_return(status: 201, body: {
          id: "SETUP-2",
          customer: { id: "customer_paypal_2" },
          links: [{ rel: "self", href: "#{sandbox_base}/v3/vault/setup-tokens/SETUP-2" }]
        }.to_json)

      expect {
        gw.start_wallet_setup(reference: reference, return_url: return_url, cancel_url: cancel_url)
      }.to raise_error(Payments::Errors::ApiError, /approve/)
    end

    it "raises ApiError when the setup token id is missing" do
      stub_request(:post, "#{sandbox_base}/v3/vault/setup-tokens")
        .to_return(status: 201, body: {
          links: [{ rel: "approve", href: "https://www.sandbox.paypal.com/agreements/approve?approval_session_id=x" }]
        }.to_json)

      expect {
        gw.start_wallet_setup(reference: reference, return_url: return_url, cancel_url: cancel_url)
      }.to raise_error(Payments::Errors::ApiError)
    end
  end

  describe "#complete_wallet_setup" do
    let(:setup_id) { "SETUP-APPROVE" }
    let(:request_id) { "complete-SETUP-APPROVE" }

    def stub_setup_token(status:, customer_id: "customer_paypal_1")
      stub_request(:get, "#{sandbox_base}/v3/vault/setup-tokens/#{setup_id}")
        .to_return(status: 200, body: {
          id: setup_id, status: status, customer: { id: customer_id }
        }.to_json)
    end

    def stub_payment_token(id: "tok_paypal_1", customer_id: "customer_paypal_1")
      stub_request(:post, "#{sandbox_base}/v3/vault/payment-tokens")
        .with(
          body: { payment_source: { token: { id: setup_id, type: "SETUP_TOKEN" } } }.to_json,
          headers: { "PayPal-Request-Id" => request_id }
        )
        .to_return(status: 201, body: {
          id: id, customer: { id: customer_id }
        }.to_json)
    end

    %w[APPROVED VAULTED TOKENIZED].each do |status|
      it "exchanges a #{status} setup token for a payment token" do
        stub_setup_token(status: status)
        stub_payment_token

        res = gw.complete_wallet_setup(setup_id: setup_id, psp_customer_id: "customer_paypal_1", request_id: request_id)
        expect(res).to eq(status: :approved, psp_payment_method_id: "tok_paypal_1", psp_customer_id: "customer_paypal_1")
      end
    end

    %w[CREATED PAYER_ACTION_REQUIRED].each do |status|
      it "returns :pending for #{status}" do
        stub_setup_token(status: status)

        res = gw.complete_wallet_setup(setup_id: setup_id, psp_customer_id: "customer_paypal_1", request_id: request_id)
        expect(res).to eq(status: :pending, psp_payment_method_id: nil, psp_customer_id: "customer_paypal_1")
        expect(a_request(:post, "#{sandbox_base}/v3/vault/payment-tokens")).not_to have_been_made
      end
    end

    it "returns :failed for any other setup-token status" do
      stub_setup_token(status: "EXPIRED")

      res = gw.complete_wallet_setup(setup_id: setup_id, psp_customer_id: "customer_paypal_1", request_id: request_id)
      expect(res).to eq(status: :failed, psp_payment_method_id: nil, psp_customer_id: "customer_paypal_1")
    end

    it "raises TenantMismatch when the stored customer id differs from the setup token" do
      stub_setup_token(status: "APPROVED", customer_id: "customer_other")

      expect {
        gw.complete_wallet_setup(setup_id: setup_id, psp_customer_id: "customer_paypal_1", request_id: request_id)
      }.to raise_error(Payments::Errors::TenantMismatch)
      expect(a_request(:post, "#{sandbox_base}/v3/vault/payment-tokens")).not_to have_been_made
    end

    it "skips the customer check when no local psp_customer_id was stored" do
      stub_setup_token(status: "APPROVED", customer_id: "customer_other")
      stub_payment_token(customer_id: "customer_other")

      res = gw.complete_wallet_setup(setup_id: setup_id, psp_customer_id: nil, request_id: request_id)
      expect(res).to include(status: :approved, psp_customer_id: "customer_other")
    end
  end

  describe "#charge_token" do
    let(:order) { instance_double(Payments::Order, amount: 9.99, currency: "usd", subject: "Monthly Plan") }
    let(:payment) { instance_double(Payments::Payment, out_trade_no: "ct-pp-1") }
    let(:pm) { instance_double(Payments::PaymentMethod, psp_payment_method_id: "tok_paypal_1") }
    let(:expected_order_body) do
      {
        intent: "CAPTURE",
        purchase_units: [{
          invoice_id: "ct-pp-1",
          custom_id: "PAYPAL_MERCHANT_ID",
          amount: { currency_code: "USD", value: "9.99" },
          description: "Monthly Plan"
        }],
        payment_source: {
          paypal: {
            vault_id: "tok_paypal_1",
            stored_credential: {
              payment_initiator: "MERCHANT",
              usage: "SUBSEQUENT",
              usage_pattern: "SUBSCRIPTION_PREPAID"
            }
          }
        }
      }
    end

    def completed_order(capture_status:, capture_id: "CAP-PP-1")
      {
        id: "ORDER-MIT-1",
        status: "COMPLETED",
        purchase_units: [{
          payments: {
            captures: [{
              id: capture_id,
              status: capture_status,
              amount: { value: "9.99", currency_code: "USD" },
              create_time: "2026-12-16T12:00:00Z"
            }]
          }
        }]
      }
    end

    it "creates a merchant-initiated CAPTURE order against the vaulted PayPal wallet" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .with(body: expected_order_body.to_json, headers: { "PayPal-Request-Id" => "ct-pp-1" })
        .to_return(status: 201, body: completed_order(capture_status: "COMPLETED").to_json)

      res = gw.charge_token(order: order, payment: payment, payment_method: pm)
      expect(res).to include(
        status: :succeeded,
        psp_transaction_id: "CAP-PP-1",
        amount: BigDecimal("9.99"),
        currency: "USD",
        settled_at: Time.utc(2026, 12, 16, 12, 0, 0)
      )
    end

    it "returns :failed for a COMPLETED order whose capture is DECLINED" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: completed_order(capture_status: "DECLINED").to_json)

      expect(gw.charge_token(order: order, payment: payment, payment_method: pm)).to include(status: :failed, psp_transaction_id: "CAP-PP-1")
    end

    it "returns :failed for a COMPLETED order whose capture is FAILED" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: completed_order(capture_status: "FAILED").to_json)

      expect(gw.charge_token(order: order, payment: payment, payment_method: pm)).to include(status: :failed, psp_transaction_id: "CAP-PP-1")
    end

    it "returns :pending with the order id when a COMPLETED order's capture is still PENDING" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: completed_order(capture_status: "PENDING").to_json)

      expect(gw.charge_token(order: order, payment: payment, payment_method: pm)).to include(
        status: :pending, psp_transaction_id: "ORDER-MIT-1",
        prepay_payload: { "paypal_order_id" => "ORDER-MIT-1" }
      )
    end

    it "returns :failed for a VOIDED order" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: { id: "ORDER-VOID", status: "VOIDED" }.to_json)

      expect(gw.charge_token(order: order, payment: payment, payment_method: pm))
        .to include(status: :failed, psp_transaction_id: "ORDER-VOID")
    end

    it "returns :requires_action for PAYER_ACTION_REQUIRED" do
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .to_return(status: 201, body: { id: "ORDER-SCA", status: "PAYER_ACTION_REQUIRED" }.to_json)

      expect(gw.charge_token(order: order, payment: payment, payment_method: pm))
        .to include(status: :requires_action, psp_transaction_id: "ORDER-SCA")
    end

    %w[CREATED SAVED APPROVED].each do |status|
      it "returns :pending with the order id when the order is #{status}" do
        stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
          .to_return(status: 201, body: { id: "ORDER-#{status}", status: status }.to_json)

        expect(gw.charge_token(order: order, payment: payment, payment_method: pm)).to include(
          status: :pending, psp_transaction_id: "ORDER-#{status}",
          prepay_payload: { "paypal_order_id" => "ORDER-#{status}" }
        )
      end
    end
  end

  describe "#charge_subscription" do
    it "delegates to charge_token using subscription.payment_method and payment.amount" do
      pm = instance_double(Payments::PaymentMethod, psp_payment_method_id: "tok_paypal_sub")
      sub = instance_double(Payments::Subscription, plan_name: "Gold", currency: "usd", payment_method: pm)
      payment = instance_double(Payments::Payment, out_trade_no: "ct-sub-pp", amount: 5.00, payment_order: nil)
      captured = nil
      stub_request(:post, "#{sandbox_base}/v2/checkout/orders")
        .with { |req| captured = req; true }
        .to_return(status: 201, body: {
          id: "ORDER-SUB", status: "COMPLETED",
          purchase_units: [{ payments: { captures: [{ id: "CAP-SUB", status: "COMPLETED" }] } }]
        }.to_json)

      res = gw.charge_subscription(subscription: sub, payment: payment)
      expect(res).to include(status: :succeeded, psp_transaction_id: "CAP-SUB")
      body = JSON.parse(captured.body)
      expect(body.dig("payment_source", "paypal", "vault_id")).to eq("tok_paypal_sub")
      expect(body.dig("purchase_units", 0, "amount", "value")).to eq("5.00")
      expect(captured.headers["Paypal-Request-Id"]).to eq("ct-sub-pp")
    end
  end

  describe "#subscribe and #cancel_subscription" do
    it "keeps subscribe local" do
      expect(gw.subscribe(subscription: instance_double("Payments::Subscription"))).to eq({ status: :pending_sign })
    end

    it "keeps cancel_subscription local" do
      expect(gw.cancel_subscription(subscription: instance_double("Payments::Subscription"))).to eq({ status: :cancelled })
    end
  end

  describe "#detach_token" do
    let(:pm) { instance_double(Payments::PaymentMethod, psp_payment_method_id: "tok_detach") }

    it "DELETEs the payment token and treats HTTP 204 as removed" do
      stub_request(:delete, "#{sandbox_base}/v3/vault/payment-tokens/tok_detach")
        .with(headers: { "Authorization" => "Bearer test_bearer_token" })
        .to_return(status: 204, body: "")

      expect(gw.detach_token(payment_method: pm)).to eq({ status: :removed })
    end

    it "treats HTTP 200 as removed" do
      stub_request(:delete, "#{sandbox_base}/v3/vault/payment-tokens/tok_detach")
        .to_return(status: 200, body: "{}")

      expect(gw.detach_token(payment_method: pm)).to eq({ status: :removed })
    end

    it "treats HTTP 404 as already removed" do
      stub_request(:delete, "#{sandbox_base}/v3/vault/payment-tokens/tok_detach")
        .to_return(status: 404, body: { name: "RESOURCE_NOT_FOUND" }.to_json)

      expect(gw.detach_token(payment_method: pm)).to eq({ status: :removed })
    end

    it "raises ApiError for other client errors" do
      stub_request(:delete, "#{sandbox_base}/v3/vault/payment-tokens/tok_detach")
        .to_return(status: 403, body: { name: "NOT_AUTHORIZED" }.to_json)

      expect { gw.detach_token(payment_method: pm) }.to raise_error(Payments::Errors::ApiError)
    end
  end

  describe "#fetch_payment_method" do
    it "returns the PayPal brand with blank card fields" do
      stub_request(:get, "#{sandbox_base}/v3/vault/payment-tokens/tok_fetch")
        .to_return(status: 200, body: {
          id: "tok_fetch",
          payment_source: { paypal: { email_address: "payer@example.com" } }
        }.to_json)

      expect(gw.fetch_payment_method("tok_fetch")).to eq(
        brand: "paypal", last4: nil, exp_month: nil, exp_year: nil
      )
    end
  end

  describe "#parse_webhook" do
    it "maps VAULT.PAYMENT-TOKEN.DELETED to payment_method_revoked" do
      payload = { "event_type" => "VAULT.PAYMENT-TOKEN.DELETED", "resource" => { "id" => "tok_revoked" } }
      expect(gw.parse_webhook(payload)).to eq([
        { kind: :payment_method_revoked, psp_payment_method_id: "tok_revoked", raw: payload }
      ])
    end

    it "ignores VAULT.PAYMENT-TOKEN.CREATED" do
      expect(gw.parse_webhook("event_type" => "VAULT.PAYMENT-TOKEN.CREATED", "resource" => { "id" => "tok_new" })).to eq([])
    end

    it "ignores VAULT.PAYMENT-TOKEN.DELETION-INITIATED" do
      expect(gw.parse_webhook("event_type" => "VAULT.PAYMENT-TOKEN.DELETION-INITIATED", "resource" => { "id" => "tok_going" })).to eq([])
    end

    it "still maps PAYMENT.CAPTURE.COMPLETED" do
      event = gw.parse_webhook(
        "event_type" => "PAYMENT.CAPTURE.COMPLETED",
        "resource" => { "id" => "CAP-1", "invoice_id" => "pp-1",
                        "amount" => { "currency_code" => "USD", "value" => "1.00" } }
      ).sole
      expect(event).to include(kind: :payment, out_trade_no: "pp-1", state: :succeeded)
    end
  end

  describe ".extract_merchant_id for VAULT events" do
    def vault_body(token_id, event_type: "VAULT.PAYMENT-TOKEN.DELETED")
      { event_type: event_type, resource: { id: token_id } }.to_json
    end

    it "routes a member token through CredentialResolver for that tenant" do
      customer = create(:customer)
      Current.customer = customer
      merchant = create(:payment_merchant_account, :paypal, customer: customer, merchant_id: "PP-MEMBER-MID", status: "active")
      create(:payment_method, customer: customer, provider: "paypal", psp_payment_method_id: "tok_member", brand: "paypal")

      expect(described_class.extract_merchant_id({}, vault_body("tok_member"))).to eq(merchant.merchant_id)
    end

    it "routes a billing token through its pinned MerchantAccount" do
      platform = ensure_platform_customer
      tenant = create(:customer)
      actor = create(:user, :admin, customer: tenant)
      Current.customer = platform
      sandbox = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: platform.id, provider: "paypal", mode: "sandbox") ||
                create(:payment_merchant_account, :paypal, customer: platform, merchant_id: "PP-SANDBOX-MID", status: "active")
      pinned = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: platform.id, provider: "paypal", mode: "production") ||
               create(:payment_merchant_account, :paypal, :production, customer: platform,
                      merchant_id: "PP-BILLING-MID", status: "active")
      token = create(:payment_method, customer: platform, user_id: nil, billing_customer_id: tenant.id,
                     billing_authorized_by_id: actor.id, provider: "paypal", psp_payment_method_id: "tok_billing",
                     brand: "paypal", last4: nil)
      mandate = create(:payment_subscription, customer: platform, provider: "paypal", managed_by: "billing",
                       status: "active", payment_method_id: token.id, next_charge_at: nil)
      create(:billing_payment_method, customer: tenant, provider: "paypal", merchant_account: pinned,
             payments_subscription_id: mandate.id)

      expect(described_class.extract_merchant_id({}, vault_body("tok_billing"))).to eq(pinned.merchant_id)
      expect(pinned.merchant_id).not_to eq(sandbox.merchant_id)
    end

    it "returns nil for a billing token without a mandate" do
      platform = ensure_platform_customer
      tenant = create(:customer)
      actor = create(:user, :admin, customer: tenant)
      Current.customer = platform
      create(:payment_method, customer: platform, user_id: nil, billing_customer_id: tenant.id,
             billing_authorized_by_id: actor.id, provider: "paypal", psp_payment_method_id: "tok_orphan",
             brand: "paypal", last4: nil)

      expect(described_class.extract_merchant_id({}, vault_body("tok_orphan"))).to be_nil
    end

    it "returns nil for an unknown vault token" do
      expect(described_class.extract_merchant_id({}, vault_body("tok_unknown"))).to be_nil
    end
  end
end
