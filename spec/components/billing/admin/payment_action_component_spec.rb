# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::PaymentActionComponent, type: :component do
  def render_action(action)
    render_inline described_class.new(action: action, amount: "$29.00 USD", currency: "USD",
                                      status_url: "/12345678/status", result_url: "https://example.test/done")
  end

  it "renders nothing without a known provider step" do
    render_action(nil)
    expect(page).not_to have_css("[data-payment-action]")
    render_action({ kind: :unknown })
    expect(page).not_to have_css("[data-payment-action]")
  end

  it "mounts the Stripe card form with its translated messages and pay button" do
    render_action({ kind: :stripe_card, publishable_key: "pk_test", client_secret: "pi_secret" })
    mount = page.find('[data-controller="payments--stripe-card"]')
    expect(mount["data-payments--stripe-card-publishable-key-value"]).to eq("pk_test")
    expect(mount["data-payments--stripe-card-client-secret-value"]).to eq("pi_secret")
    expect(mount["data-payments--stripe-card-result-url-value"]).to eq("https://example.test/done")
    expect(mount["data-payments--stripe-card-server-error-value"]).to eq(I18n.t("comp_payments.stripe.server_error"))
    expect(page).to have_button(I18n.t("settings_billing.checkout.pay_amount", amount: "$29.00 USD"))
    expect(page).to have_css('[data-payments--stripe-card-target="error"][role="alert"]', visible: :all)
  end

  it "mounts PayPal buttons against the status poll" do
    render_action({ kind: :paypal_buttons, provider: "paypal", client_id: "cid", paypal_order_id: "ORDER-1" })
    mount = page.find('[data-controller="payments--paypal-buttons"]')
    expect(mount["data-payments--paypal-buttons-paypal-order-id-value"]).to eq("ORDER-1")
    expect(mount["data-payments--paypal-buttons-status-url-value"]).to eq("/12345678/status")
    expect(mount["data-payments--paypal-buttons-currency-value"]).to eq("USD")
  end

  it "renders a scalable inline QR code that polls for the result" do
    render_action({ kind: :qr, provider: "wechat_pay", code_url: "weixin://wxpay/bizpayurl?pr=abc" })
    expect(page).to have_css('[data-controller="payments--qr-poll"][data-payments--qr-poll-status-url-value="/12345678/status"]')
    expect(page).to have_text(I18n.t("comp_payments.qr.instruction", provider: I18n.t("settings_billing.payment_methods.providers.wechat_pay")))
    svg = described_class.new(action: { kind: :qr, code_url: "weixin://x" }, amount: "", currency: "CNY",
                              status_url: "", result_url: "").qr_svg
    expect(svg).to match(/<svg[^>]*\sviewBox="0 0 \d+ \d+"/)
    expect(svg).not_to match(/<svg[^>]*\swidth="/)
    expect(page.native.to_html).not_to include("api.qrserver.com")
  end

  it "hands off to the H5 page with a tap-to-continue fallback" do
    render_action({ kind: :h5, provider: "alipay", url: "https://m.alipay.com/pay" })
    expect(page).to have_css('[data-controller="payments--h5-redirect"][data-payments--h5-redirect-url-value="https://m.alipay.com/pay"]')
    expect(page).to have_link(I18n.t("comp_payments.h5_redirect.tap_to_continue"), href: "https://m.alipay.com/pay")
  end

  it "invokes the in-app JSAPI with only the provider's call parameters" do
    render_action({ kind: :jsapi, provider: "wechat_pay", jsapi_params: { "package" => "prepay_id=wx1" } })
    mount = page.find('[data-controller="payments--jsapi-invoker"]')
    expect(mount["data-payments--jsapi-invoker-provider-value"]).to eq("wechat_pay")
    expect(JSON.parse(mount["data-payments--jsapi-invoker-params-value"])).to eq("package" => "prepay_id=wx1")
  end
end
