# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::VaultWallet do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }
  let(:return_url) { "https://example.com/paypal/return" }
  let(:cancel_url) { "https://example.com/paypal/cancel" }
  let(:gateway_result) do
    { setup_id: "SETUP-1", psp_customer_id: "PAYPAL-CUS-1", approve_url: "https://paypal.example/approve" }
  end

  before do
    Current.customer = customer
    allow(Payments::Gateway).to receive(:start_wallet_setup).and_return(gateway_result)
    allow(Payments::RecurringGateways).to receive(:for) do |cust, **|
      next [] unless cust&.id == customer.id

      [Payments::Gateways::Stripe, Payments::Gateways::Paypal, Payments::Gateways::WechatPay]
    end
  end

  after { Current.reset }

  def vault(**overrides)
    described_class.call(customer: customer, user: user, provider: "paypal",
                         return_url: return_url, cancel_url: cancel_url, **overrides)
  end

  it "calls the gateway with a reference that includes the reserved payment method id" do
    result = vault
    pm = result[:payment_method]

    expect(Payments::Gateway).to have_received(:start_wallet_setup).with(
      customer: customer,
      provider: "paypal",
      reference: "mpm-#{customer.id}-#{pm.id}",
      return_url: return_url,
      cancel_url: cancel_url
    )
  end

  it "persists a pending paypal wallet row bound to the setup" do
    pm = vault[:payment_method]
    expect(pm).to be_persisted
    expect(pm.status).to eq("active")
    expect(pm.provider).to eq("paypal")
    expect(pm.brand).to eq("paypal")
    expect(pm.user_id).to eq(user.id)
    expect(pm.customer_id).to eq(customer.id)
    expect(pm.psp_customer_id).to eq("PAYPAL-CUS-1")
    expect(pm.psp_payment_method_id).to eq("pending:SETUP-1")
    expect(pm.pending_setup_id).to eq("SETUP-1")
    expect(pm).not_to be_chargeable
  end

  it "returns the approve_url from the gateway" do
    expect(vault[:approve_url]).to eq("https://paypal.example/approve")
  end

  it "counts a setup still waiting on the provider against the cap" do
    reserved = []
    allow(Payments::Gateway).to receive(:start_wallet_setup) do
      reserved << Payments::PaymentMethod.pending.where(user_id: user.id, provider: "paypal").count
      gateway_result
    end

    vault
    expect(reserved).to eq([1])
  end

  it "refuses another wallet setup once the member holds the cap of live unconfirmed setups" do
    described_class::MAX_PENDING_SETUPS.times do |i|
      create(:payment_method, customer: customer, user: user, provider: "paypal", brand: "paypal",
                              psp_payment_method_id: "pending:setup_#{i}", status: "active")
    end

    expect { vault }.to raise_error(Payments::Errors::SetupLimitReached)
    expect(Payments::Gateway).not_to have_received(:start_wallet_setup)
  end

  it "releases the reservation when the provider refuses the setup" do
    allow(Payments::Gateway).to receive(:start_wallet_setup).and_raise(Payments::Errors::TransportError, "timeout")

    expect { vault }.to raise_error(Payments::Errors::TransportError)
    expect(Payments::PaymentMethod.where(user_id: user.id).pluck(:status)).to eq(["removed"])
  end

  it "rejects a user from another tenant" do
    stranger = create(:user, :member, customer: create(:customer))
    expect {
      described_class.call(customer: customer, user: stranger, provider: "paypal",
                           return_url: return_url, cancel_url: cancel_url)
    }.to raise_error(Payments::Errors::TenantMismatch)
    expect(Payments::Gateway).not_to have_received(:start_wallet_setup)
  end

  it "rejects a card-vaulting provider" do
    expect {
      vault(provider: "stripe")
    }.to raise_error(Payments::Errors::Error, /wallet/)
    expect(Payments::Gateway).not_to have_received(:start_wallet_setup)
  end
end
