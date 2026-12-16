# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::CheckoutPaymentOptionsComponent, type: :component do
  def option(key, one_time: true, renewal: nil, payment_method: nil)
    Billing::CheckoutOptions::Option.new(key: key, one_time: one_time, renewal: renewal, payment_method: payment_method)
  end

  def render_options(options, **overrides)
    render_inline described_class.new(options: options, url: "/checkouts", method: :post, submit_label: "Pay $29.00 USD",
                                      currency: "USD", hidden: { plan_code: "starter-monthly" }, **overrides)
  end

  it "offers one radio card per option, the first selected, and explains each" do
    saved = double(provider: "stripe", display_label: "Visa •••• 4242")
    render_options([
      option("saved", one_time: false, payment_method: saved),
      option("wechat_pay", renewal: :pay_and_sign),
      option("paypal", renewal: :setup),
      option("alipay")
    ])

    expect(page.all("input[type=radio][name='checkout[payment]']").map(&:value)).to eq(%w[saved wechat_pay paypal alipay])
    expect(page).to have_css("#checkout_payment_saved[checked]")
    expect(page.find("[data-checkout-option='saved']")).to have_text("Visa •••• 4242")
    expect(page.find("[data-checkout-option='saved']")).to have_text(I18n.t("comp_billing.payment_method.default_badge"))
    wechat = I18n.t("settings_billing.payment_methods.providers.wechat_pay")
    expect(page.find("[data-checkout-option='wechat_pay']")).to have_text(I18n.t("settings_billing.checkout.options.pay_and_sign", provider: wechat))
    paypal = I18n.t("settings_billing.payment_methods.providers.paypal")
    expect(page.find("[data-checkout-option='paypal']")).to have_text(I18n.t("settings_billing.checkout.options.setup", provider: paypal))
    alipay = I18n.t("settings_billing.payment_methods.providers.alipay")
    expect(page.find("[data-checkout-option='alipay']")).to have_text(I18n.t("settings_billing.checkout.options.one_time", provider: alipay))
    expect(page).to have_css("input[type=hidden][name='checkout[plan_code]'][value='starter-monthly']", visible: :all)
    expect(page).to have_button("Pay $29.00 USD")
  end

  it "shows the payment error next to the choices" do
    render_options([option("stripe")], error: "Choose a payment method")
    expect(page).to have_css("fieldset[aria-describedby='checkout_payment_error']")
    expect(page).to have_css("#checkout_payment_error[role=alert]", text: "Choose a payment method")
  end

  it "explains when no provider can collect the payment and offers no submit" do
    render_options([])
    expect(page).to have_text(I18n.t("settings_billing.one_time_payment.empty_title"))
    expect(page).not_to have_button("Pay $29.00 USD")
  end

  it "submits without a payment choice when nothing is due" do
    render_options([], payment_required: false, submit_label: "Start free trial")
    expect(page).not_to have_text(I18n.t("settings_billing.one_time_payment.empty_title"))
    expect(page).to have_button("Start free trial")
  end
end
