# frozen_string_literal: true
require "rails_helper"
require_relative "../partition_b_helpers"

RSpec.describe Billing::Providers::Paypal do
  include BillingPartitionBHelpers
  before { allow_test_root_transaction }

  def paypal_aggregate
    aggregate = billing_aggregate
    Payments::PlatformGateway.for_provider("paypal").update!(available: true)
    account = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: aggregate.fetch(:platform).id, provider: "paypal", mode: "sandbox") ||
      create(:payment_merchant_account, :paypal, customer: aggregate.fetch(:platform))
    allow(Billing::AvailableProviders).to receive(:call).and_return([{ key: "paypal", setup_kind: :redirect, supported_currencies: %w[USD] }])
    aggregate.merge(paypal_account: account)
  end

  it "sets up a PayPal wallet, confirms the vault token, and charges the mandate" do
    aggregate = paypal_aggregate
    account = aggregate.fetch(:paypal_account)
    allow(Payments::Gateway).to receive(:start_wallet_setup).and_return(
      setup_id: "SETUP-1", psp_customer_id: "customer_paypal_1", approve_url: "https://paypal.test/approve"
    )
    result = Billing::Activities::SetUpPaymentMethod.call(
      customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "paypal",
      request_key: SecureRandom.uuid,
      return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods"
    )
    method = result.payment_method
    expect(result.status).to eq(:authorization_required)
    expect(result.action).to eq(kind: :redirect, url: "https://paypal.test/approve")
    expect(method.authorization_reference).to eq("SETUP-1")
    expect(Payments::Gateway).to have_received(:start_wallet_setup).with(hash_including(
      customer: aggregate.fetch(:platform), provider: "paypal",
      reference: "bpm-#{method.customer_id}-#{method.id}", merchant_account: account
    ))
    token = method.payments_subscription.payment_method
    expect(token).to have_attributes(provider: "paypal", brand: "paypal", last4: nil,
      customer_id: 81_721_200, billing_customer_id: method.customer_id, chargeable?: false)
    expect(token.pending_setup_id).to eq("SETUP-1")

    allow(Payments::Gateway).to receive(:complete_wallet_setup).and_return(
      status: :approved, psp_payment_method_id: "tok_paypal_1", psp_customer_id: "customer_paypal_1"
    )
    expect(Billing::PaymentAuthorization.confirm!(payment_method: method).status).to eq(:active)
    expect(Payments::Gateway).to have_received(:complete_wallet_setup).with(hash_including(
      payment_method: token, request_id: "bpm-#{method.id}", merchant_account: account
    ))
    expect(token.reload).to have_attributes(psp_payment_method_id: "tok_paypal_1", brand: "paypal", last4: nil, chargeable?: true)
    expect(method.reload).to be_active
    expect(method.is_default).to be(true)

    invoice = aggregate.fetch(:invoice)
    capture = { status: :succeeded, psp_transaction_id: "CAP-1", amount: BigDecimal("100"), currency: "USD", settled_at: Time.current }
    allow(Payments::Gateway).to receive(:charge_subscription).and_return(capture)
    allow(Payments::Gateway).to receive(:query).and_return(capture)
    collected = Billing::Collector.collect(invoice, trigger: :recovery)
    expect(collected.status).to eq(:succeeded)
    attempt = invoice.collection_attempts.sole
    expect(attempt.payment.flow).to eq("card")
    expect(attempt.payment.attempt_context["operation"]).to eq("billing_collection")
    expect(attempt.payment_method).to eq(method)
  end

  it "revokes a billing token from a verified VAULT.PAYMENT-TOKEN.DELETED event" do
    aggregate = paypal_aggregate
    account = aggregate.fetch(:paypal_account)
    method = create(:billing_payment_method, customer: aggregate.fetch(:tenant), provider: "paypal",
      merchant_account: account, authorized_by_id: aggregate.fetch(:actor).id, requested_default: true)
    token = Payments::PaymentMethod.create!(customer_id: aggregate.fetch(:platform).id, user_id: nil, provider: "paypal",
      billing_customer_id: method.customer_id, billing_authorized_by_id: method.authorized_by_id, status: "active",
      psp_customer_id: "customer_paypal_1", psp_payment_method_id: "tok_paypal_del", brand: "paypal")
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "paypal", payment_method: token,
      managed_by: "billing", metadata: { "billing_owned" => true }, next_charge_at: nil, currency: "usd",
      external_ref: "billing-pm-#{method.customer_id}-paypal-#{method.id}")
    method.update!(payments_subscription: mandate, authorization_reference: "SETUP-DEL", status: "active")
    payload = { "event_type" => "VAULT.PAYMENT-TOKEN.DELETED", "resource" => { "id" => "tok_paypal_del" } }

    result = Billing::PaymentAuthorization.handle_verified_event!(account: account, payload: payload)
    expect(result.reason).to eq(:authorization_revoked)
    expect(method.reload.status).to eq("failed")
    expect(method.failure_code).to eq("authorization_revoked")
    expect(mandate.reload.status).to eq("cancelled")
  end

  it "does not correlate a vault deletion for another merchant account" do
    aggregate = paypal_aggregate
    other = create(:payment_merchant_account, :paypal, :production, customer: aggregate.fetch(:platform))
    method = create(:billing_payment_method, customer: aggregate.fetch(:tenant), provider: "paypal",
      merchant_account: aggregate.fetch(:paypal_account), authorized_by_id: aggregate.fetch(:actor).id)
    token = Payments::PaymentMethod.create!(customer_id: aggregate.fetch(:platform).id, user_id: nil, provider: "paypal",
      billing_customer_id: method.customer_id, billing_authorized_by_id: method.authorized_by_id, status: "active",
      psp_customer_id: "customer_paypal_1", psp_payment_method_id: "tok_other", brand: "paypal")
    mandate = create(:payment_subscription, customer: aggregate.fetch(:platform), provider: "paypal", payment_method: token,
      managed_by: "billing", metadata: { "billing_owned" => true }, currency: "usd",
      external_ref: "billing-pm-#{method.customer_id}-paypal-#{method.id}")
    method.update!(payments_subscription: mandate, authorization_reference: "SETUP-X", status: "active")

    expect(described_class.correlate(account: other, payload: {
      "event_type" => "VAULT.PAYMENT-TOKEN.DELETED", "resource" => { "id" => "tok_other" }
    })).to be_nil
  end
end
