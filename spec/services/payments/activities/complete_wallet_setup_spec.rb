# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::CompleteWalletSetup do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }
  let(:payment_method) do
    create(:payment_method, customer: customer, user: user, provider: "paypal", brand: "paypal",
                            psp_customer_id: "PAYPAL-CUS-1",
                            psp_payment_method_id: "pending:SETUP-1", status: "active")
  end

  before do
    Current.customer = customer
    allow(Payments::Gateway).to receive(:complete_wallet_setup).and_return(
      status: :approved, psp_payment_method_id: "vault_pp_1", psp_customer_id: "PAYPAL-CUS-1"
    )
  end

  after { Current.reset }

  def complete(pm = payment_method, owner: user)
    described_class.call(customer: customer, user: owner, payment_method: pm)
  end

  it "saves an approved setup as a chargeable paypal wallet" do
    expect(complete).to eq(:saved)

    payment_method.reload
    expect(payment_method.psp_payment_method_id).to eq("vault_pp_1")
    expect(payment_method.psp_customer_id).to eq("PAYPAL-CUS-1")
    expect(payment_method.brand).to eq("paypal")
    expect(payment_method.last4).to be_nil
    expect(payment_method.status).to eq("active")
    expect(payment_method).to be_chargeable
    expect(Payments::Gateway).to have_received(:complete_wallet_setup).with(
      customer: customer, payment_method: payment_method, request_id: "mpm-#{payment_method.id}"
    )
  end

  it "returns :pending when the gateway is still waiting on the payer" do
    allow(Payments::Gateway).to receive(:complete_wallet_setup).and_return(
      status: :pending, psp_payment_method_id: nil, psp_customer_id: "PAYPAL-CUS-1"
    )

    expect(complete).to eq(:pending)
    expect(payment_method.reload.psp_payment_method_id).to eq("pending:SETUP-1")
    expect(payment_method).not_to be_chargeable
  end

  it "removes the row and returns :failed when the gateway rejects the setup" do
    allow(Payments::Gateway).to receive(:complete_wallet_setup).and_return(
      status: :failed, psp_payment_method_id: nil, psp_customer_id: "PAYPAL-CUS-1"
    )

    expect(complete).to eq(:failed)
    expect(payment_method.reload.status).to eq("removed")
  end

  it "is idempotent when the wallet is already saved" do
    payment_method.update!(psp_payment_method_id: "vault_pp_1", brand: "paypal", last4: nil)

    expect(complete).to eq(:saved)
    expect(Payments::Gateway).not_to have_received(:complete_wallet_setup)
    expect(payment_method.reload.psp_payment_method_id).to eq("vault_pp_1")
  end

  it "does not overwrite the token when the pending placeholder changed during approval" do
    allow(Payments::Gateway).to receive(:complete_wallet_setup) do
      payment_method.update!(psp_payment_method_id: "pending:OTHER")
      { status: :approved, psp_payment_method_id: "vault_pp_1", psp_customer_id: "PAYPAL-CUS-1" }
    end

    expect(complete).to eq(:pending)
    expect(payment_method.reload.psp_payment_method_id).to eq("pending:OTHER")
  end

  it "rejects another member's row" do
    other = create(:user, :member, customer: customer)
    expect { complete(payment_method, owner: other) }.to raise_error(Payments::Errors::TenantMismatch)
    expect(Payments::Gateway).not_to have_received(:complete_wallet_setup)
    expect(payment_method.reload.psp_payment_method_id).to eq("pending:SETUP-1")
  end

  it "rejects a payment method from another tenant" do
    other_customer = create(:customer)
    Current.customer = other_customer
    foreign = create(:payment_method, customer: other_customer, user: create(:user, :member, customer: other_customer),
                                      provider: "paypal", brand: "paypal",
                                      psp_payment_method_id: "pending:FOREIGN", status: "active")
    Current.customer = customer

    expect { complete(foreign) }.to raise_error(Payments::Errors::TenantMismatch)
    expect(foreign.reload.psp_payment_method_id).to eq("pending:FOREIGN")
  end
end
