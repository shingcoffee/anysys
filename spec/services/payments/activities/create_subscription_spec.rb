# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::CreateSubscription do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }

  let(:payment_method) do
    create(:payment_method,
           customer:              customer,
           user:                  user,
           provider:              "stripe",
           psp_customer_id:       "cus_123",
           psp_payment_method_id: "pm_visa_1",
           status:                "active")
  end

  before do
    Current.customer = customer
    allow(Payments::Gateway).to receive(:subscribe).and_return(status: :pending_sign)
    allow(Payments::RecurringGateways).to receive(:for) do |cust, **|
      next [] unless cust&.id == customer.id

      [Payments::Gateways::Stripe, Payments::Gateways::Paypal, Payments::Gateways::WechatPay]
    end
  end

  after { Current.reset }

  def call(**overrides)
    described_class.call(
      customer: customer, user: user, provider: "stripe", payment_method: payment_method,
      plan_name: "Gold", amount: 20.00, cycle: "monthly", currency: "usd", **overrides
    )
  end

  describe "token path" do
    it "creates an active subscription bound to the member, payment method and provider" do
      result = call

      expect(result.status).to eq(:created)
      expect(result.errors).to be_nil
      sub = result.subscription
      expect(sub).to be_persisted
      expect(sub.status).to eq("active")
      expect(sub.provider).to eq("stripe")
      expect(sub.payment_method_id).to eq(payment_method.id)
      expect(sub.user_id).to eq(user.id)
      expect(sub.customer_id).to eq(customer.id)
      expect(sub.amount).to eq(20.00)
      expect(sub.currency).to eq("usd")
    end

    it "anchors the first charge at now so ChargeDueSubscriptions can pick it up immediately" do
      freeze_time do
        sub = call.subscription
        expect(sub.next_charge_at).to be_within(1.second).of(Time.current)
      end
    end

    it "mints a unique external_ref" do
      expect(call.subscription.external_ref).to be_present
    end

    it "invokes the gateway subscribe hook" do
      call
      expect(Payments::Gateway).to have_received(:subscribe).with(customer: customer, subscription: kind_of(Payments::Subscription))
    end

    it "returns the existing live subscription instead of inserting a second" do
      first  = call
      second = call
      expect(second.status).to eq(:created)
      expect(second.subscription.id).to eq(first.subscription.id)
      expect(Payments::Subscription.where(payment_method_id: payment_method.id).count).to eq(1)
      expect(Payments::Gateway).to have_received(:subscribe).once
    end

    it "deduplicates a paused enrollment without reactivating it or creating another agreement" do
      first = call
      first.subscription.mark_paused!

      expect { expect(call.subscription.id).to eq(first.subscription.id) }.not_to change(Payments::Subscription, :count)
      expect(first.subscription.reload.status).to eq("paused")
      expect(Payments::Gateway).to have_received(:subscribe).once
    end

    it "calls the gateway outside the enrollment lock and preserves concurrent cancellation" do
      payment_method
      baseline = ActiveRecord::Base.connection.open_transactions
      allow(Payments::Gateway).to receive(:subscribe) do |customer:, subscription:|
        expect(ActiveRecord::Base.connection.open_transactions).to eq(baseline)
        Payments::Subscription.find(subscription.id).mark_cancelled!
        { status: :pending_sign }
      end

      expect(call.subscription.status).to eq("cancelled")
      expect(Payments::Subscription.where(payment_method_id: payment_method.id).sole.status).to eq("cancelled")
    end

    it "still enrolls a different plan on the same card" do
      call
      other = call(plan_name: "Silver")
      expect(other.subscription.plan_name).to eq("Silver")
      expect(Payments::Subscription.where(payment_method_id: payment_method.id).count).to eq(2)
    end

    it "allows a new enroll after the matching live subscription is cancelled" do
      first = call
      first.subscription.mark_cancelled!
      second = call
      expect(second.subscription.id).not_to eq(first.subscription.id)
      expect(second.subscription.status).to eq("active")
    end

    it "activates a stranded pending_sign row instead of reporting it as done" do
      stranded = create(:payment_subscription,
        customer: customer, user: user, provider: "stripe", payment_method: payment_method,
        external_ref: "stranded-pending", plan_name: "Gold", amount: 20.00,
        cycle: "monthly", currency: "usd", status: "pending_sign")

      result = call

      expect(result.subscription.id).to eq(stranded.id)
      expect(result.subscription.status).to eq("active")
      expect(Payments::Gateway).to have_received(:subscribe).once
    end

    it "returns invalid and writes nothing when the payment method is a billing vault token" do
      platform = ensure_platform_customer(name: "Platform Owner")
      Current.customer = platform
      token = create(:payment_method,
        customer: platform, user_id: nil, billing_customer_id: customer.id,
        billing_authorized_by_id: user.id, provider: "stripe", status: "active")
      Current.customer = customer

      expect {
        result = described_class.call(
          customer: customer, user: user, provider: "stripe", payment_method: token,
          plan_name: "Gold", amount: 20.00, cycle: "monthly", currency: "usd"
        )
        expect(result.status).to eq(:invalid)
        expect(result.errors.details[:payment_method].map { |d| d[:error] }).to include(:payment_method_invalid)
      }.not_to change(Payments::Subscription, :count)
    end

    it "returns invalid and writes nothing when the member belongs to another customer" do
      stranger = create(:user, :member, customer: create(:customer))

      expect {
        result = call(user: stranger)
        expect(result.status).to eq(:invalid)
        expect(result.errors.details[:user].map { |d| d[:error] }).to include(:member_invalid)
      }.not_to change(Payments::Subscription, :count)
    end

    it "does not leave a pending_sign row when the gateway is missing credentials" do
      allow(Payments::Gateway).to receive(:subscribe)
        .and_raise(Payments::Errors::CredentialsMissing, "none")

      expect { call }.to raise_error(Payments::Errors::CredentialsMissing)
      expect(Payments::Subscription.where(customer_id: customer.id)).to be_empty
    end
  end

  describe "wechat_pay path" do
    def wechat(**overrides)
      described_class.call(
        customer: customer, user: user, provider: "wechat_pay", payment_method: nil,
        plan_name: "Gold", amount: 20.00, cycle: "monthly", currency: "cny", **overrides
      )
    end

    it "creates a pending_sign payments-managed row with an agreement_code and no gateway call" do
      result = wechat

      expect(result.status).to eq(:created)
      sub = result.subscription
      expect(sub.status).to eq("pending_sign")
      expect(sub.provider).to eq("wechat_pay")
      expect(sub.user_id).to eq(user.id)
      expect(sub.payment_method_id).to be_nil
      expect(sub.agreement_code).to match(/\Aac[0-9A-Za-z]{30}\z/)
      expect(sub.external_ref).to be_present
      expect(sub.next_charge_at).to be_nil
      expect(Payments::Gateway).not_to have_received(:subscribe)
    end

    it "rejects a second live wechat_pay subscription for the same member" do
      wechat
      expect {
        result = wechat
        expect(result.status).to eq(:invalid)
        expect(result.errors.details[:user].map { |d| d[:error] }).to include(:live_subscription_exists)
      }.not_to change(Payments::Subscription, :count)
    end

    it "rejects a non-cny wechat_pay currency without writing" do
      expect {
        result = wechat(currency: "usd")
        expect(result.status).to eq(:invalid)
        expect(result.errors.details[:currency].map { |d| d[:error] }).to include(:currency_unsupported)
      }.not_to change(Payments::Subscription, :count)
    end

    it "rejects a non-monthly wechat_pay cycle without writing" do
      expect {
        result = wechat(cycle: "weekly")
        expect(result.status).to eq(:invalid)
        expect(result.errors.details[:cycle].map { |d| d[:error] }).to include(:cycle_unsupported)
      }.not_to change(Payments::Subscription, :count)
    end
  end
end
