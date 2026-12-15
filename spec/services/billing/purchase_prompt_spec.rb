# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::PurchasePrompt do
  def prompt_for(customer, at: Time.current) = described_class.for(customer: customer, at: at)

  it "returns nil for a nil customer and for the platform owner" do
    expect(prompt_for(nil)).to be_nil
    expect(prompt_for(build(:customer, id: Authentication::User::PLATFORM_CUSTOMER_ID))).to be_nil
  end

  it "returns :free_plan for a free-fallback customer when an active paid plan exists" do
    create(:billing_plan)
    customer = create(:customer)
    entitlements = Billing::Entitlements.for(customer: customer)

    prompt = prompt_for(customer)
    expect(prompt.kind).to eq(:free_plan)
    expect(prompt.plan_name).to eq(entitlements.plan_snapshot["name"].presence)
    expect(prompt.plan_name).to be_present
    expect(prompt.reason).to be_nil
    expect(prompt.invoice_count).to eq(0)
    expect(prompt.invoice_id).to be_nil
    expect(prompt.invoice_number).to be_nil
    expect(prompt.due_at).to be_nil
    expect(prompt.access_deadline).to be_nil
    expect(prompt.outstanding).to eq([])
    expect(prompt.overdue).to be(false)
  end

  it "returns nil when no active paid plan is purchasable" do
    create(:billing_plan, :default_plan)
    expect(prompt_for(create(:customer))).to be_nil

    create(:billing_plan, :inactive)
    expect(prompt_for(create(:customer))).to be_nil

    create(:billing_plan, active: false, archived_at: Time.current)
    expect(prompt_for(create(:customer))).to be_nil
  end

  it "returns nil for an active or trialing paid subscription with no unpaid invoices" do
    create(:billing_plan)
    expect(prompt_for(create(:billing_subscription).customer)).to be_nil
    expect(prompt_for(create(:billing_subscription, :trialing).customer)).to be_nil
  end

  it "returns nil for a pending live subscription without an open invoice" do
    expect(prompt_for(create(:billing_subscription, status: "pending").customer)).to be_nil
  end

  it "returns nil for a paused subscription even though its entitlements read as free" do
    subscription = create(:billing_subscription, :paused)

    expect(Billing::Entitlements.for(customer: subscription.customer)).to be_free
    expect(prompt_for(subscription.customer)).to be_nil
  end

  it "returns :unpaid_invoice for one future-due open invoice on an active subscription" do
    subscription = create(:billing_subscription)
    due_at = 1.week.from_now
    invoice = create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
                     total_cents: 2900, due_at: due_at)

    prompt = prompt_for(subscription.customer)
    expect(prompt.kind).to eq(:unpaid_invoice)
    expect(prompt.reason).to eq(:settle)
    expect(prompt.invoice_count).to eq(1)
    expect(prompt.invoice_id).to eq(invoice.id)
    expect(prompt.invoice_number).to eq(invoice.number)
    expect(prompt.overdue).to be(false)
    expect(prompt.due_at).to eq(invoice.due_at)
    expect(prompt.plan_name).to eq(subscription.plan_snapshot["name"].presence || subscription.plan.name)
    expect(prompt.outstanding).to eq([{ currency: "USD", total_cents: 2900 }])
    expect(prompt.access_deadline).to be_nil
  end

  it "uses reason :activate for an open initial invoice on a pending subscription" do
    subscription = create(:billing_subscription, status: "pending")
    create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
           purpose: "initial", total_cents: 9900, due_at: 1.week.from_now)

    expect(prompt_for(subscription.customer).reason).to eq(:activate)
  end

  it "uses reason :keep_access while a past-due subscription is in its grace window" do
    subscription = create(:billing_subscription, :past_due, current_period_end: 1.day.ago)
    create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
           total_cents: 9900, due_at: 1.day.ago)
    entitlements = Billing::Entitlements.for(customer: subscription.customer)

    prompt = prompt_for(subscription.customer)
    expect(entitlements.source).to eq(:grace)
    expect(prompt.reason).to eq(:keep_access)
    expect(prompt.access_deadline).to eq(entitlements.expires_at)
  end

  it "marks the prompt overdue when the oldest unpaid due_at is in the past" do
    subscription = create(:billing_subscription)
    create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
           total_cents: 2900, due_at: 2.days.ago)

    expect(prompt_for(subscription.customer).overdue).to be(true)
  end

  it "sorts invoices without a due date after dated ones" do
    subscription = create(:billing_subscription)
    create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription, due_at: nil)
    dated = create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
                   due_at: 3.days.from_now)

    expect(prompt_for(subscription.customer).due_at).to eq(dated.due_at)
  end

  it "counts uncollectible invoices and ignores draft, paid, and void" do
    subscription = create(:billing_subscription)
    customer = subscription.customer
    create(:billing_invoice, customer: customer, subscription: subscription, total_cents: 1000)
    create(:billing_invoice, :open, :paid, customer: customer, subscription: subscription, total_cents: 2000)
    create(:billing_invoice, :void, customer: customer, subscription: subscription, total_cents: 3000)
    expect(prompt_for(customer)).to be_nil

    uncollectible = create(:billing_invoice, :open, customer: customer, subscription: subscription,
                           total_cents: 400, status: "uncollectible", due_at: 1.week.from_now)
    prompt = prompt_for(customer)
    expect(prompt.kind).to eq(:unpaid_invoice)
    expect(prompt.invoice_count).to eq(1)
    expect(prompt.invoice_id).to eq(uncollectible.id)
    expect(prompt.outstanding).to eq([{ currency: "USD", total_cents: 400 }])
  end

  it "aggregates multiple unpaid invoices without a single invoice identity" do
    subscription = create(:billing_subscription, currency: "USD")
    customer = subscription.customer
    older = create(:billing_invoice, :open, customer: customer, subscription: subscription,
                   total_cents: 2900, due_at: 2.days.from_now)
    create(:billing_invoice, :open, customer: customer, subscription: subscription,
           total_cents: 100, status: "uncollectible", due_at: 1.week.from_now)
    create(:billing_invoice, :open, customer: customer, subscription: subscription,
           total_cents: 19900, currency: "CNY", due_at: 3.days.from_now)

    prompt = prompt_for(customer)
    expect(prompt.kind).to eq(:unpaid_invoice)
    expect(prompt.invoice_count).to eq(3)
    expect(prompt.invoice_id).to be_nil
    expect(prompt.invoice_number).to be_nil
    expect(prompt.due_at).to eq(older.due_at)
    expect(prompt.outstanding).to eq([
      { currency: "CNY", total_cents: 19900 },
      { currency: "USD", total_cents: 3000 }
    ])
  end

  it "lets an unpaid invoice beat a free-plan entitlement" do
    subscription = create(:billing_subscription, :cancelled)
    create(:billing_invoice, :open, customer: subscription.customer, subscription: subscription,
           total_cents: 9900, due_at: 3.days.from_now)

    expect(Billing::Entitlements.for(customer: subscription.customer)).to be_free
    expect(prompt_for(subscription.customer).kind).to eq(:unpaid_invoice)
  end

  it "never counts another customer's unpaid invoices" do
    customer = create(:customer)
    other = create(:customer)
    foreign = create(:billing_subscription, customer: other)
    create(:billing_invoice, :open, customer: other, subscription: foreign, total_cents: 9900, due_at: 1.week.from_now)

    Current.set(customer: other) do
      prompt = prompt_for(customer)
      expect(prompt.kind).to eq(:free_plan)
      expect(prompt.invoice_count).to eq(0)
    end
  end
end
