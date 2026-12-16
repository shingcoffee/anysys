# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::CreateAttempt do
  let_it_be(:customer) { create(:customer) }
  let(:order) { create(:payment_order, external_ref: "ca-order", amount: 2.00, subject: "s") }

  before { Current.customer = customer }

  def create_attempt
    described_class.call(customer: customer, prefix: "ch", payment_order: order, provider: "alipay",
                         flow: "qr", amount: order.amount)
  end

  it "inserts an attempt under a fresh prefixed out_trade_no" do
    payment = create_attempt

    expect(payment).to be_persisted
    expect(payment).to have_attributes(payment_order: order, provider: "alipay", flow: "qr", amount: 2.00,
                                       status: "created", customer_id: customer.id)
    expect(payment.out_trade_no).to start_with("ch")
    expect(create_attempt.out_trade_no).not_to eq(payment.out_trade_no)
  end

  it "refuses a new attempt past the plan's monthly payment limit" do
    set_free_plan_limits("payment" => 1)
    create(:payment, customer: customer, status: "succeeded", paid_at: Time.current)

    expect { create_attempt }.to raise_error(Payments::Errors::PlanLimitReached)
    expect(order.payments).to be_empty
  end
end
