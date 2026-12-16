# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Activities::AbandonCheckout do
  let!(:free_plan) { create(:billing_plan, :default_plan, trial_days: 7) }
  let(:customer) { create(:customer) }
  let(:paid) { create(:billing_plan, code: "starter-monthly", amount_usd: 29, amount_cny: 199) }
  let(:at) { Time.current.change(usec: 0) }

  def purchase
    Billing::Activities::Purchase.call(customer: customer, plan: paid, request_key: SecureRandom.uuid, collect: false)
  end

  it "voids the unpaid initial invoice and ends the pending enrollment" do
    purchased = purchase

    result = described_class.call(invoice: purchased.invoice, at: at)

    expect(result.status).to eq(:cancelled)
    expect(purchased.invoice.reload).to be_void
    expect(purchased.subscription.reload).to have_attributes(status: "cancelled", ended_at: at, cancelled_at: at,
                                                             cancel_at_period_end: false)
    expect(Billing::Entitlements.current_subscription(customer: customer)).to be_nil
  end

  it "refuses while a payment may still be in flight" do
    purchased = purchase
    allow(Billing::Collector).to receive(:unresolved?).and_return(true)

    result = described_class.call(invoice: purchased.invoice)

    expect(result).to have_attributes(status: :conflict, reason: :collection_in_flight)
    expect(purchased.subscription.reload.status).to eq("pending")
    expect(purchased.invoice.reload).not_to be_void
  end

  it "leaves a settled enrollment alone" do
    purchased = purchase
    purchased.subscription.update_columns(status: "active")

    expect(described_class.call(invoice: purchased.invoice).status).to eq(:unchanged)
    expect(purchased.invoice.reload).not_to be_void
  end
end
