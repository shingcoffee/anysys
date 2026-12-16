# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::RecordCapture do
  let_it_be(:customer) { create(:customer) }
  let(:order) { create(:payment_order, external_ref: "rc-order", amount: 30.00, currency: "USD", subject: "s") }
  let(:payment) do
    create(:payment, payment_order: order, provider: "stripe", flow: "card", out_trade_no: "rc-1",
                     amount: 30.00, status: "pending")
  end

  before { Current.customer = customer }

  def record(amount: BigDecimal("30.00"), currency: "usd", **options)
    described_class.call(payment: payment, amount: amount, currency: currency, psp_transaction_id: "pi_rc",
                         at: Time.zone.parse("2026-12-01T10:00:00Z"), notify: { "id" => "pi_rc" }, **options)
  end

  it "records a capture that matches the payment" do
    expect(record).to be(true)

    expect(payment.reload).to have_attributes(status: "succeeded", psp_transaction_id: "pi_rc",
                                              paid_at: Time.zone.parse("2026-12-01T10:00:00Z"))
    expect(order.reload.status).to eq("paid")
  end

  it "treats a missing amount and currency as not asserted" do
    expect(record(amount: nil, currency: nil)).to be(true)
    expect(payment.reload.status).to eq("succeeded")
  end

  it "refuses an amount mismatch and leaves the payment open for review" do
    expect(record(amount: BigDecimal("0.30"))).to be(false)
    expect(payment.reload.status).to eq("pending")
  end

  it "refuses a currency mismatch" do
    expect(record(currency: "EUR")).to be(false)
    expect(payment.reload.status).to eq("pending")
  end

  it "refuses a missing amount when the caller requires one" do
    expect(record(amount: nil, amount_required: true)).to be(false)
    expect(payment.reload.status).to eq("pending")
  end

  describe "paused subscription reactivation" do
    let(:subscription) do
      create(:payment_subscription, customer: customer, provider: "stripe", external_ref: "rc-sub", plan_name: "gold",
                                    amount: 30.00, currency: "usd", cycle: "monthly", status: "paused",
                                    next_charge_at: 2.days.ago)
    end
    let(:order) do
      create(:payment_order, external_ref: Payments::Order.subscription_period_ref(subscription.id, Date.current),
                             amount: 30.00, currency: "USD", subject: "gold")
    end

    it "reactivates the period's paused subscription, re-anchored from now" do
      record

      expect(subscription.reload.status).to eq("active")
      expect(subscription.next_charge_at).to be > Time.current
    end

    it "does not reactivate when the capture is refused" do
      record(amount: BigDecimal("1.00"))
      expect(subscription.reload.status).to eq("paused")
    end

    it "leaves a subscription charged through another provider paused" do
      subscription.update!(provider: "paypal")
      record
      expect(subscription.reload.status).to eq("paused")
    end
  end

  describe ".from_result" do
    let(:settled_at) { Time.zone.parse("2026-12-02T08:00:00Z") }

    it "fills what the result omits from the gateway's reading of the raw payload" do
      result = { status: :succeeded, psp_transaction_id: "pi_raw",
                 raw: { "amount_received" => 3000, "currency" => "usd", "latest_charge" => { "created" => settled_at.to_i } } }

      expect(described_class.from_result(payment: payment, result: result)).to be(true)
      expect(payment.reload).to have_attributes(status: "succeeded", psp_transaction_id: "pi_raw",
                                                paid_at: settled_at, raw_notify: result[:raw])
    end

    it "prefers the result's own amount, currency and time and stores the given notify payload" do
      result = { status: :succeeded, psp_transaction_id: "pi_own", amount: BigDecimal("30.00"), currency: "USD",
                 settled_at: settled_at, raw: { "amount_received" => 1 } }

      expect(described_class.from_result(payment: payment, result: result, notify: { "kept" => true })).to be(true)
      expect(payment.reload).to have_attributes(paid_at: settled_at, raw_notify: { "kept" => true })
    end

    context "when the gateway demands a reported amount" do
      let(:order) { create(:payment_order, external_ref: "rc-pp", amount: 30.00, currency: "USD", subject: "s") }
      let(:payment) do
        create(:payment, payment_order: order, provider: "paypal", flow: "card", out_trade_no: "rc-pp-1",
                         amount: 30.00, status: "pending")
      end
      let(:result) { { status: :succeeded, psp_transaction_id: "pp_1", raw: { "id" => "pp_1" } } }

      it "refuses a capture without an amount" do
        expect(described_class.from_result(payment: payment, result: result)).to be(false)
        expect(payment.reload.status).to eq("pending")
      end

      it "records it when the caller opts out of the reported-amount rule" do
        expect(described_class.from_result(payment: payment, result: result, enforce_reported_amount: false)).to be(true)
        expect(payment.reload.status).to eq("succeeded")
      end
    end
  end

  describe ".settle_invoice!" do
    it "is a no-op for a commerce order" do
      expect(Billing::Activities::MarkInvoicePaid).not_to receive(:call)
      expect(described_class.settle_invoice!(payment)).to be_nil
    end

    it "ignores a billing-shaped reference outside the platform customer" do
      order.update!(external_ref: Payments::Order.billing_invoice_ref(123))
      expect(Billing::Activities::MarkInvoicePaid).not_to receive(:call)
      expect(described_class.settle_invoice!(payment)).to be_nil
    end
  end
end
