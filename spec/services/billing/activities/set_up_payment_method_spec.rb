# frozen_string_literal: true

require "rails_helper"
require_relative "../partition_b_helpers"

RSpec.describe Billing::Activities::SetUpPaymentMethod do
  include BillingPartitionBHelpers
  before { allow_test_root_transaction }

  it "uses the official Stripe SDK with stable keys and persists only a pending platform token" do
    aggregate = billing_aggregate
    key = SecureRandom.uuid
    customer_request = stub_request(:post, "https://api.stripe.com/v1/customers")
      .with { |request| request.headers.fetch("Idempotency-Key").match?(/\Abilling-method-\d+-customer\z/) }
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: { id: "cus_new" }.to_json)
    setup_request = stub_request(:post, "https://api.stripe.com/v1/setup_intents")
      .with { |request| request.headers.fetch("Idempotency-Key").match?(/\Abilling-method-\d+-setup\z/) }
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: { id: "seti_new", client_secret: "seti_secret" }.to_json)
    result = described_class.call(customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "stripe",
      request_key: key, return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")
    method = result.payment_method
    expect(result.status).to eq(:authorization_required)
    expect(result.action).to include(kind: :stripe_setup, client_secret: "seti_secret")
    expect(method.authorization_reference).to eq("seti_new")
    token = method.payments_subscription.payment_method
    expect(token.customer_id).to eq(81_721_200)
    expect(token.user_id).to be_nil
    expect(token.billing_customer_id).to eq(method.customer_id)
    expect(token.chargeable?).to be(false)
    expect(aggregate.fetch(:method).reload.is_default).to be(true)
    expect(method.attributes.values).not_to include("seti_secret")
    expect(customer_request).to have_been_requested.once
    expect(setup_request).to have_been_requested.once
  end

  it "returns pending after lost Stripe setup response without discarding correlation" do
    aggregate = billing_aggregate
    allow(Payments::Gateway).to receive(:billing_vault_card).and_raise(Payments::Errors::TransportError, "lost")
    key = SecureRandom.uuid
    2.times do
      result = described_class.call(customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "stripe", request_key: key,
        return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")
      expect(result.status).to eq(:pending)
    end
    expect(Billing::PaymentMethod.where(customer_id: aggregate.fetch(:tenant).id, request_key: key).count).to eq(1)
  end

  it "returns pay_and_sign_required for WeChat Pay instead of starting a wallet setup" do
    aggregate = billing_aggregate(currency: "CNY")
    Payments::PlatformGateway.for_provider("wechat_pay").update!(available: true)
    account = create(:payment_merchant_account, :wechat_pay, customer: aggregate.fetch(:platform))
    account.write_credentials(api_key_v2: "k", papay_plan_id: "123")
    allow(Billing::AvailableProviders).to receive(:call).and_return(
      [{ key: "wechat_pay", setup_kind: :pay_and_sign, supported_currencies: %w[CNY] }]
    )
    expect(Payments::Gateway).not_to receive(:start_wallet_setup)
    result = described_class.call(customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "wechat_pay",
      request_key: SecureRandom.uuid, return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")
    expect(result.reason).to eq(:pay_and_sign_required)
  end

  it "rejects a provider the subscription's interval cannot authorize before preparing anything" do
    aggregate = billing_aggregate(currency: "CNY", purpose: "renewal")
    aggregate.fetch(:subscription).update_column(:interval, "yearly")
    allow(Billing::AvailableProviders).to receive(:call).and_call_original
    allow(Payments::EligibleGateways).to receive(:for).and_return([Payments::Gateways::Stripe, Payments::Gateways::Alipay])
    expect(Billing::Activities::PrepareRenewalAuthorization).not_to receive(:call)

    result = described_class.call(customer: aggregate.fetch(:tenant), actor: aggregate.fetch(:actor), provider: "alipay",
      request_key: SecureRandom.uuid, return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")

    expect(result).to have_attributes(status: :invalid, reason: :provider_unavailable)
    expect(result.errors[:provider]).to include(I18n.t("admin_settings.errors.validations.provider_not_available"))
    expect(Billing::PaymentMethod.where(customer_id: aggregate.fetch(:tenant).id, provider: "alipay")).to be_empty
  end

  it "rejects a cross-tenant authorizer before preparing any PSP resource" do
    aggregate = billing_aggregate
    stranger = create(:user, :admin)
    expect(Payments::Gateway).not_to receive(:billing_vault_card)
    result = described_class.call(customer: aggregate.fetch(:tenant), actor: stranger, provider: "stripe", request_key: SecureRandom.uuid,
      return_url: "https://example.test/#{aggregate.fetch(:tenant).id}/admin/settings/billing/payment_methods")
    expect(result.reason).to eq(:admin_required)
  end
end
