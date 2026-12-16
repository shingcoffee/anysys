# frozen_string_literal: true

require "rails_helper"
require_relative "partition_b_helpers"

RSpec.describe Billing::PaymentAuthorization do
  include BillingPartitionBHelpers

  it "activates only the provider-confirmed customer-bound token and never schedules general recurring charges" do
    aggregate = billing_aggregate
    method = aggregate.fetch(:method)
    method.update!(status: "pending", is_default: false)
    aggregate.fetch(:mandate).update!(status: "pending_sign")
    payload = setup_evidence(aggregate)
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(payload)
    expect(described_class.confirm!(payment_method: method).status).to eq(:active)
    expect(method.reload.is_default).to be(true)
    expect(aggregate.fetch(:mandate).reload.next_charge_at).to be_nil
    expect(aggregate.fetch(:mandate).billing_owned?).to be(true)
  end

  it "rejects a browser hash or a provider event for another merchant" do
    aggregate = billing_aggregate
    method = aggregate.fetch(:method)
    expect { described_class.confirm!(payment_method: method, verified_event: setup_evidence(aggregate)) }.to raise_error(Payments::Errors::TenantMismatch)
    account = create(:payment_merchant_account, :stripe, customer: create(:customer))
    event = described_class.verified_event(account: account, payload: setup_evidence(aggregate))
    expect { described_class.confirm!(payment_method: method, verified_event: event) }.to raise_error(Payments::Errors::TenantMismatch)
  end

  it "rejects a genuine Stripe token attached to a different PSP customer" do
    aggregate = billing_aggregate
    payload = setup_evidence(aggregate)
    payload["payment_method"]["customer"] = "cus_other"
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(payload)
    expect { described_class.confirm!(payment_method: aggregate.fetch(:method)) }.to raise_error(Payments::Errors::TenantMismatch)
  end

  it "does not resurrect a removed method on a late verified setup" do
    aggregate = billing_aggregate
    method = aggregate.fetch(:method)
    Billing::Activities::RemovePaymentMethod.call(payment_method: method)
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(setup_evidence(aggregate))
    expect(described_class.confirm!(payment_method: method).reason).to eq(:method_removed)
    expect(method.reload.status).to eq("removed")
    expect(method.revocation_state).to eq("pending")
    expect(aggregate.fetch(:mandate).reload.status).to eq("cancelled")
    expect(aggregate.fetch(:token).reload.status).to eq("removed")
  end

  it "routes an exact signed Alipay agreement before trade processing" do
    aggregate = billing_aggregate
    account = create(:payment_merchant_account, :alipay, customer: aggregate.fetch(:platform))
    method = create(:billing_payment_method, customer: aggregate.fetch(:tenant), provider: "alipay", merchant_account: account, authorized_by_id: aggregate.fetch(:actor).id)
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "alipay", currency: "cny", status: "pending_sign", managed_by: "billing", external_ref: "billing-pm-#{method.customer_id}-alipay-#{method.id}")
    method.update!(payments_subscription: mandate, authorization_reference: mandate.external_ref)
    result = described_class.handle_verified_event!(account: account, payload: { "external_agreement_no" => mandate.external_ref, "agreement_no" => "agr_1", "status" => "NORMAL" })
    expect(result.status).to eq(:active)
    expect(mandate.reload.psp_agreement_id).to eq("agr_1")
    expect(mandate.next_charge_at).to be_nil
  end

  it "retrieves an existing Stripe action on GET without mutating authorization or replaying setup" do
    aggregate = billing_aggregate
    method = aggregate.fetch(:method)
    method.update!(status: "pending", is_default: false)
    payload = setup_evidence(aggregate, status: "requires_payment_method").merge("client_secret" => "seti_existing_secret")
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(payload)
    expect(Payments::Gateway).not_to receive(:billing_vault_card)
    before = [method.attributes, aggregate.fetch(:mandate).attributes, aggregate.fetch(:token).attributes]
    action = described_class.action_for(payment_method: method, return_url: "https://example.test/#{method.customer_id}/admin/settings/billing/payment_methods/#{method.id}/authorization")
    expect(action).to include(kind: :stripe_setup, client_secret: "seti_existing_secret")
    expect([method.reload.attributes, aggregate.fetch(:mandate).reload.attributes, aggregate.fetch(:token).reload.attributes]).to eq(before)
  end

  it "does not activate a succeeded setup as a side effect of the authorization GET" do
    aggregate = billing_aggregate
    method = aggregate.fetch(:method)
    method.update!(status: "pending", is_default: false)
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(setup_evidence(aggregate))
    expect(described_class.action_for(payment_method: method, return_url: "https://example.test")).to be_nil
    expect(method.reload.status).to eq("pending")
  end

  it "does not demote a compatible default when a different-currency pending setup completes" do
    aggregate = billing_aggregate
    original = aggregate.fetch(:method)
    replacement = create(:billing_payment_method, customer: original.customer, provider: "stripe", merchant_account: aggregate.fetch(:account),
      authorized_by_id: aggregate.fetch(:actor).id, requested_default: true)
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "stripe", currency: "cny", managed_by: "billing", status: "pending_sign",
      next_charge_at: nil, external_ref: "billing-pm-#{replacement.customer_id}-stripe-#{replacement.id}")
    replacement.update!(payments_subscription: mandate, authorization_reference: "seti_replacement")
    described_class.ensure_billing_token!(replacement, "cus_replacement")
    payload = setup_evidence(aggregate.merge(method: replacement, token: mandate.reload.payment_method))
    payload["payment_method"]["id"] = "pm_replacement"
    allow(Payments::Gateway).to receive(:billing_setup_intent).and_return(payload)
    expect(described_class.confirm!(payment_method: replacement).status).to eq(:active)
    expect(replacement.reload.is_default).to be(false)
    expect(original.reload.is_default).to be(true)
    expect(Billing::Activities::MakeDefaultPaymentMethod.call(customer: original.customer, payment_method: replacement).reason).to eq(:currency_mismatch)
  end

  it "leaves trade notifications carrying an agreement reference to the trade dispatcher" do
    aggregate = billing_aggregate
    account = create(:payment_merchant_account, :alipay, customer: aggregate.fetch(:platform))
    payload = { "agreement_no" => "agreement_trade", "trade_status" => "TRADE_SUCCESS", "notify_type" => "trade_status_sync", "out_trade_no" => "billing-invoice-1-1" }
    expect(described_class.handle_verified_event!(account: account, payload: payload)).to be_nil
  end

  describe ".authorizer?" do
    it "admits the tenant's own admin and the platform owner only" do
      tenant = create(:customer)
      admin = create(:user, :admin, customer: tenant)

      expect(described_class.authorizer?(admin, tenant.id)).to be(true)
      expect(described_class.authorizer?(admin, create(:customer).id)).to be(false)
      expect(described_class.authorizer?(create(:user, :member, customer: tenant), tenant.id)).to be(false)
      expect(described_class.authorizer?(find_or_create_platform_owner, tenant.id)).to be(true)
      expect(described_class.authorizer?(nil, tenant.id)).to be(false)
    end

    it "requires the owner role to sit under the platform customer" do
      stray_owner = double("user", admin?: false, owner?: true, customer_id: 123)
      expect(described_class.authorizer?(stray_owner, 123)).to be(false)
    end
  end

  describe ".action_for on the authorization GET" do
    let(:return_url) { "https://example.test/return" }

    def paypal_pending_method(aggregate)
      allow_test_root_transaction
      Payments::PlatformGateway.for_provider("paypal").update!(available: true)
      Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: aggregate.fetch(:platform).id, provider: "paypal", mode: "sandbox") ||
        create(:payment_merchant_account, :paypal, customer: aggregate.fetch(:platform))
      allow(Billing::AvailableProviders).to receive(:call).and_return([{ key: "paypal", setup_kind: :redirect, supported_currencies: %w[USD] }])
      allow(Payments::Gateway).to receive(:start_wallet_setup).and_return(
        setup_id: "SETUP-1", psp_customer_id: "customer_paypal_1", approve_url: "https://paypal.test/approve"
      )
      Billing::Activities::SetUpPaymentMethod.call(customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "paypal",
        request_key: SecureRandom.uuid, return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")
        .payment_method
    end

    it "returns the PayPal approval stored at setup without starting another wallet setup" do
      method = paypal_pending_method(billing_aggregate)
      mandate = method.payments_subscription
      expect(mandate.metadata).to include("billing_setup_approval" => { "reference" => "SETUP-1", "url" => "https://paypal.test/approve" })
      before = [method.reload.attributes, mandate.reload.attributes]

      expect(described_class.action_for(payment_method: method, return_url: return_url)).to eq(kind: :redirect, url: "https://paypal.test/approve")
      method.update_columns(status: "failed")
      expect(described_class.action_for(payment_method: method, return_url: return_url)).to eq(kind: :redirect, url: "https://paypal.test/approve")
      expect(Payments::Gateway).to have_received(:start_wallet_setup).once
      expect([method.reload.attributes.except("status"), mandate.reload.attributes]).to eq([before.first.except("status"), before.last])
    end

    it "returns no PayPal action once the method stops awaiting that approval" do
      method = paypal_pending_method(billing_aggregate)

      method.update_columns(authorization_expires_at: 1.minute.ago)
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
      method.update_columns(authorization_expires_at: 1.hour.from_now, authorization_reference: "SETUP-OTHER")
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
      method.update_columns(authorization_reference: "SETUP-1", status: "active")
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
      method.update_columns(status: "pending", removed_at: Time.current)
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
      method.update_columns(removed_at: nil)
      allow(Billing::AvailableProviders).to receive(:call).and_return([])
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
      expect(Payments::Gateway).to have_received(:start_wallet_setup).once
    end

    it "re-signs the Alipay agreement locally for the bound external reference only" do
      aggregate = billing_aggregate(currency: "CNY")
      Payments::PlatformGateway.for_provider("alipay").update!(available: true)
      account = create(:payment_merchant_account, :alipay, customer: aggregate.fetch(:platform))
      method = create(:billing_payment_method, customer: aggregate.fetch(:tenant), provider: "alipay", merchant_account: account,
        authorized_by_id: aggregate.fetch(:actor).id, authorization_expires_at: 1.hour.from_now)
      mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "alipay", currency: "cny", cycle: "monthly",
        amount: 123, status: "pending_sign", managed_by: "billing", external_ref: "billing-pm-#{method.customer_id}-alipay-#{method.id}")
      method.update!(payments_subscription: mandate, authorization_reference: mandate.external_ref)
      allow(Billing::AvailableProviders).to receive(:call).and_return([{ key: "alipay", setup_kind: :redirect, supported_currencies: %w[CNY] }])

      # A page API must sign locally; WebMock fails any unexpected network call.
      action = described_class.action_for(payment_method: method, return_url: return_url)
      expect(action).to include(kind: :provider_form, method: "post")
      expect(JSON.parse(action.fetch(:fields).fetch("biz_content")).fetch("external_agreement_no")).to eq(mandate.external_ref)

      method.update_columns(authorization_reference: "billing-pm-elsewhere")
      expect(described_class.action_for(payment_method: method.reload, return_url: return_url)).to be_nil
    end
  end
end
