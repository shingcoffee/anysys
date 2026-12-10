# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::VaultCard do
  let_it_be(:customer) { create(:customer) }
  let(:gateway_result) do
    { client_secret: "seti_secret_xxx", psp_customer_id: "cus_abc123" }
  end
  let(:user)       { create(:user, customer: customer) }
  let(:return_url) { "https://example.com/return" }

  before do
    Current.customer = customer
    allow(Payments::Gateway).to receive(:vault_card).and_return(gateway_result)
  end

  def vault(**overrides)
    described_class.call(customer: customer, user: user, provider: "stripe",
                         return_url: return_url, **overrides)
  end

  it "calls the gateway with the correct arguments" do
    vault

    expect(Payments::Gateway).to have_received(:vault_card).with(
      customer:   customer,
      user:       user,
      provider:   "stripe",
      return_url: "https://example.com/return"
    )
  end

  it "persists a PaymentMethod row with status active" do
    pm = vault[:payment_method]
    expect(pm).to be_persisted
    expect(pm.status).to eq("active")
    expect(pm.provider).to eq("stripe")
    expect(pm.psp_customer_id).to eq("cus_abc123")
    expect(pm.customer_id).to eq(customer.id)
    expect(pm.user_id).to eq(user.id)
  end

  it "sets psp_payment_method_id to a pending placeholder bound to the SetupIntent" do
    allow(Payments::Gateway).to receive(:vault_card).and_return(
      gateway_result.merge(setup_intent_id: "seti_bound")
    )
    expect(vault[:payment_method].psp_payment_method_id).to eq("pending:seti_bound")
  end

  it "returns the client_secret from the gateway" do
    expect(vault[:client_secret]).to eq("seti_secret_xxx")
  end

  describe "unconfirmed setups" do
    def pending_row(intent, created_at: Time.current, owner: user)
      create(:payment_method, customer: customer, user: owner, provider: "stripe", psp_customer_id: "cus_abc123",
                              psp_payment_method_id: "pending:#{intent}", status: "active", created_at: created_at)
    end

    it "resumes the member's newest live setup instead of creating another" do
      pending_row("seti_old", created_at: 2.hours.ago)
      newest = pending_row("seti_new", created_at: 1.hour.ago)
      allow(Payments::Gateway).to receive(:resume_setup_intent).and_return("seti_new_secret")

      result = vault

      expect(result).to eq(client_secret: "seti_new_secret", payment_method: newest)
      expect(Payments::Gateway).to have_received(:resume_setup_intent).with(customer: customer, payment_method: newest)
      expect(Payments::Gateway).not_to have_received(:vault_card)
    end

    it "creates a new setup when the newest one cannot be resumed" do
      pending_row("seti_done")
      allow(Payments::Gateway).to receive(:resume_setup_intent).and_return(nil)

      expect { vault }.to change { Payments::PaymentMethod.pending.count }.by(1)
      expect(Payments::Gateway).to have_received(:vault_card).once
    end

    it "creates a new setup when resuming fails at the provider" do
      pending_row("seti_x")
      allow(Payments::Gateway).to receive(:resume_setup_intent).and_raise(Payments::Errors::TransportError, "timeout")

      expect(vault[:client_secret]).to eq("seti_secret_xxx")
    end

    it "refuses another provider setup once the member holds the cap of live unconfirmed setups" do
      described_class::MAX_PENDING_SETUPS.times { |i| pending_row("seti_#{i}") }
      allow(Payments::Gateway).to receive(:resume_setup_intent).and_return(nil)

      expect { vault }.to raise_error(Payments::Errors::SetupLimitReached)
      expect(Payments::Gateway).not_to have_received(:vault_card)
    end

    it "ignores reapable setups and other members' setups" do
      described_class::MAX_PENDING_SETUPS.times { |i| pending_row("seti_stale_#{i}", created_at: 2.days.ago) }
      described_class::MAX_PENDING_SETUPS.times { |i| pending_row("seti_other_#{i}", owner: create(:user, customer: customer)) }
      allow(Payments::Gateway).to receive(:resume_setup_intent)

      expect(vault[:client_secret]).to eq("seti_secret_xxx")
      expect(Payments::Gateway).not_to have_received(:resume_setup_intent)
    end

    it "counts a setup still waiting on the provider against the cap" do
      reserved = []
      allow(Payments::Gateway).to receive(:vault_card) do
        reserved << Payments::PaymentMethod.pending.where(user_id: user.id).count
        gateway_result
      end

      vault
      expect(reserved).to eq([1])
    end

    it "does not resume a reservation whose provider setup has not been created yet" do
      create(:payment_method, customer: customer, user: user, provider: "stripe", psp_customer_id: nil,
                              psp_payment_method_id: "pending:reserved", status: "active")
      allow(Payments::Gateway).to receive(:resume_setup_intent)

      vault
      expect(Payments::Gateway).not_to have_received(:resume_setup_intent)
    end

    it "releases the reservation when the provider refuses the setup" do
      allow(Payments::Gateway).to receive(:vault_card).and_raise(Payments::Errors::TransportError, "timeout")

      expect { vault }.to raise_error(Payments::Errors::TransportError)
      expect(Payments::PaymentMethod.where(user_id: user.id).pluck(:status)).to eq(["removed"])
    end
  end
end
