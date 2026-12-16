# frozen_string_literal: true

require "rails_helper"
require_relative "partition_b_helpers"

RSpec.describe Billing::Collector do
  include BillingPartitionBHelpers
  before { allow_test_root_transaction }

  it "reconciles a verified Payments success whose billing projection was lost" do
    aggregate = billing_aggregate
    payment = billing_payment(aggregate)
    result = described_class.collect(aggregate.fetch(:invoice), trigger: :reconcile)
    expect(result.status).to eq(:succeeded)
    expect(aggregate.fetch(:invoice).reload.payment_id).to eq(payment.id)
    expect(aggregate.fetch(:subscription).reload.status).to eq("active")
  end

  it "keeps a query API error ambiguous instead of minting a replacement charge" do
    aggregate = billing_aggregate
    billing_payment(aggregate, state: "unknown")
    allow(Billing::Providers).to receive(:query).and_raise(Payments::Errors::ApiError.new("unavailable", code: 500))
    expect { described_class.collect(aggregate.fetch(:invoice), trigger: :reconcile) }.not_to change(Payments::Payment, :count)
    expect(aggregate.fetch(:invoice).collection_attempts.sole.reload.state).to eq("unknown")
    expect(aggregate.fetch(:invoice).reload.attempt_count).to eq(0)
  end

  it "fails an unknown one-time attempt whose provider never returned a checkout" do
    aggregate = billing_aggregate
    allow(Billing::OneTimeProviders).to receive(:call).and_return([{ key: "stripe", supported_currencies: %w[USD] }])
    allow(Payments::Gateway).to receive(:charge).and_raise(Payments::Errors::TransportError, "timeout")
    Billing::Activities::StartOneTimePayment.call(invoice: aggregate.fetch(:invoice), provider: "stripe")
    expect(Billing::Providers).not_to receive(:query)

    result = described_class.collect(aggregate.fetch(:invoice).reload, trigger: :reconcile)

    expect(result).to have_attributes(status: :failed, reason: :checkout_not_issued)
    expect(aggregate.fetch(:invoice).collection_attempts.sole.reload.state).to eq("failed")
    expect(aggregate.fetch(:invoice).reload.attempt_count).to eq(0)
  end

  it "does not start a prepared payment after local removal or request expiry" do
    aggregate = billing_aggregate
    billing_payment(aggregate, state: "prepared")
    Billing::Activities::RemovePaymentMethod.call(payment_method: aggregate.fetch(:method))
    expect(Payments::Gateway).not_to receive(:charge_subscription)
    result = described_class.collect(aggregate.fetch(:invoice), trigger: :reconcile)
    expect(result.status).to eq(:blocked)
    expect(aggregate.fetch(:invoice).collection_attempts.sole.reload.state).to eq("failed")
    expect(aggregate.fetch(:invoice).reload.attempt_count).to eq(0)
  end

  it "queries a second unresolved payment even after an older late capture settled the invoice" do
    aggregate = billing_aggregate
    invoice = aggregate.fetch(:invoice)
    first = billing_payment(aggregate)
    Billing::Activities::MarkInvoicePaid.call(invoice: invoice, payment: first, source: :gateway)
    second = billing_payment(aggregate, ordinal: 2, state: "unknown")
    allow(Billing::Providers).to receive(:query).and_return(status: :succeeded, psp_transaction_id: "pi_second", amount: BigDecimal("100"), currency: "USD", settled_at: Time.current)
    described_class.collect(invoice, trigger: :reconcile)
    expect(second.reload.status).to eq("succeeded")
    expect(invoice.reload.payment_id).to eq(first.id)
    expect(invoice.settlement_review_code).to eq("duplicate_capture")
  end

  describe "attempt helpers" do
    it "reuses the invoice's platform order and refuses one whose financial identity changed" do
      invoice = billing_aggregate.fetch(:invoice)
      order = described_class.platform_order!(invoice)

      expect(order).to have_attributes(customer_id: described_class::PLATFORM_OWNER_CUSTOMER_ID,
        external_ref: Payments::Order.billing_invoice_ref(invoice.id), amount: BigDecimal(invoice.total_cents.to_s) / 100,
        currency: invoice.currency)
      expect(described_class.platform_order!(invoice)).to eq(order)
      order.update_column(:amount, order.amount + 1)
      expect { described_class.platform_order!(invoice) }.to raise_error(Payments::Errors::OrderInFlight)
    end

    it "numbers the next attempt after the highest ordinal" do
      aggregate = billing_aggregate
      expect(described_class.next_ordinal(aggregate.fetch(:invoice))).to eq(1)
      billing_payment(aggregate, ordinal: 3, state: "failed")
      expect(described_class.next_ordinal(aggregate.fetch(:invoice))).to eq(4)
    end

    it "claims a prepared attempt for submission exactly once" do
      aggregate = billing_aggregate
      billing_payment(aggregate, state: "prepared")
      attempt = aggregate.fetch(:invoice).collection_attempts.sole
      at = Time.current.change(usec: 0)

      expect(described_class.claim_submission!(attempt, at)).to be(true)
      expect(attempt.reload).to have_attributes(state: "submitting", submitted_at: at, claimed_at: at,
        reconcile_at: at + described_class::RECONCILE_DELAY)
      expect(described_class.claim_submission!(attempt, at)).to be(false)
    end

    it "expires a request after the collection deadline or once the subscription has ended" do
      invoice = billing_aggregate.fetch(:invoice)
      deadline = invoice.collection_deadline

      expect(described_class.request_expired?(invoice, deadline)).to be(false)
      expect(described_class.request_expired?(invoice, deadline + 1.second)).to be(true)
      invoice.subscription.update_column(:status, "cancelled")
      expect(described_class.request_expired?(invoice.reload, deadline)).to be(true)
    end
  end
end
