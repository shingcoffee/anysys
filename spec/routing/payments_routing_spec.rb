require "rails_helper"

RSpec.describe "Payment routes", type: :routing do
  it "routes GET checkout" do
    expect(get: "/12345678/payments/checkout").to route_to(
      controller: "payments/checkouts", action: "show", customer_id: "12345678"
    )
  end

  it "routes POST checkout" do
    expect(post: "/12345678/payments/checkout").to route_to(
      controller: "payments/checkouts", action: "create", customer_id: "12345678"
    )
  end

  it "routes wechat_pay webhook (no tenant scope)" do
    expect(post: "/payments/webhooks/wechat_pay").to route_to(
      controller: "payments/webhooks", action: "create", provider: "wechat_pay"
    )
  end

  it "routes alipay webhook (no tenant scope)" do
    expect(post: "/payments/webhooks/alipay").to route_to(
      controller: "payments/webhooks", action: "create", provider: "alipay"
    )
  end

  # The route constraint is now a lambda that delegates to Payments::Gateways.keys
  # at request time, so every registered gateway (including Stripe) is routable
  # without any change to routes.rb.
  it "routes stripe webhook (no tenant scope)" do
    expect(post: "/payments/webhooks/stripe").to route_to(
      controller: "payments/webhooks", action: "create", provider: "stripe"
    )
  end

  it "rejects webhook for a completely unknown/unsupported provider" do
    expect(post: "/payments/webhooks/not_a_real_gateway").not_to be_routable
  end

  it "routes admin refund under modules/payments" do
    expect(post: "/12345678/admin/modules/payments/transactions/5/refunds").to route_to(
      controller: "admin/modules/payments/refunds", action: "create",
      customer_id: "12345678", transaction_id: "5"
    )
  end

  it "routes admin payments subscriptions" do
    expect(get: "/12345678/admin/modules/payments/subscriptions").to route_to(
      controller: "admin/modules/payments/subscriptions", action: "index", customer_id: "12345678"
    )
    expect(get: "/12345678/admin/modules/payments/subscriptions/new").to route_to(
      controller: "admin/modules/payments/subscriptions", action: "new", customer_id: "12345678"
    )
    expect(post: "/12345678/admin/modules/payments/subscriptions").to route_to(
      controller: "admin/modules/payments/subscriptions", action: "create", customer_id: "12345678"
    )
    expect(get: "/12345678/admin/modules/payments/subscriptions/9").to route_to(
      controller: "admin/modules/payments/subscriptions", action: "show",
      customer_id: "12345678", id: "9"
    )
    expect(post: "/12345678/admin/modules/payments/subscriptions/9/cancellation").to route_to(
      controller: "admin/modules/payments/subscription_cancellations", action: "create",
      customer_id: "12345678", subscription_id: "9"
    )
  end

  it "routes member wallet vault and subscription signatures" do
    expect(post: "/12345678/member/payments/payment_methods/wallet").to route_to(
      controller: "member/payments/payment_methods", action: "wallet", customer_id: "12345678"
    )
    expect(get: "/12345678/member/payments/payment_methods/wallet_return").to route_to(
      controller: "member/payments/payment_methods", action: "wallet_return", customer_id: "12345678"
    )
    expect(get: "/12345678/member/payments/payment_methods/4/wallet_return").to route_to(
      controller: "member/payments/payment_methods", action: "wallet_return",
      customer_id: "12345678", id: "4"
    )
    expect(post: "/12345678/member/payments/payment_methods/4/confirmation").to route_to(
      controller: "member/payments/payment_methods", action: "confirmation",
      customer_id: "12345678", id: "4"
    )
    expect(post: "/12345678/member/payments/payment_methods/setup_intent").to route_to(
      controller: "member/payments/payment_methods", action: "setup_intent", customer_id: "12345678"
    )
    expect(post: "/12345678/member/payments/subscriptions/9/signature").to route_to(
      controller: "member/payments/subscription_signatures", action: "create",
      customer_id: "12345678", subscription_id: "9"
    )
  end
end
