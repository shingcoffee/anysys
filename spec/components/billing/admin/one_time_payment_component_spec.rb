# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::OneTimePaymentComponent, type: :component do
  let(:invoice) do
    double(
      "invoice",
      id: 11,
      to_param: "11",
      number: "INV-12345678-00011",
      status: "open",
      purpose: "initial",
      currency: "USD",
      total_cents: 4950,
      period_start: Time.zone.local(2026, 6, 1),
      period_end: Time.zone.local(2026, 7, 1),
      due_at: Time.zone.local(2026, 6, 15)
    )
  end
  let(:providers) { [{ key: "stripe" }, { key: "paypal" }, { key: "alipay" }] }
  let(:urls) do
    {
      post_url: "/12345678/admin/settings/billing/invoices/11/one_time_payment",
      status_url: "/12345678/admin/settings/billing/invoices/11/one_time_payment/status",
      confirm_url: "/12345678/admin/settings/billing/invoices/11/one_time_payment/confirm",
      result_url: "/12345678/admin/settings/billing/invoices/11",
      back_url: "/12345678/admin/settings/billing/invoices/11"
    }
  end

  def render_checkout(**options)
    render_inline described_class.new(invoice: invoice, customer_id: 12345678, providers: providers, **urls, **options)
  end

  it "summarizes the invoice and offers provider tiles before a payment starts" do
    render_checkout
    expect(page).to have_text("Invoice INV-12345678-00011")
    expect(page).to have_text("One-time")
    expect(page).to have_text("$49.50 USD")
    expect(page).to have_text("This payment settles only this invoice once")
    expect(page).to have_link("Back to invoice", href: urls[:back_url])
    expect(page).to have_text("Preferred payment provider")
    expect(page).to have_css('input[name="one_time_payment[provider]"][value="stripe"]', visible: :all)
    expect(page).not_to have_text("Complete payment")
    expect(page).not_to have_css('[data-controller="payments--stripe-card"]')
    expect(page).not_to have_css('[data-payments--stripe-card-billing-setup-value]')
  end

  it "offers to pay with the chargeable saved method ahead of the one-time providers" do
    method = double(provider: "alipay", display_label: "buyer@example.com")
    render_checkout(saved_method: method)
    within("[data-saved-method-checkout]") do
      expect(page).to have_text("Alipay (China)")
      expect(page).to have_text("buyer@example.com")
      form = page.find("form[action='/12345678/admin/settings/billing/invoices/11/payment'][method='post']")
      expect(form["data-turbo"]).to eq("false")
      expect(page).to have_button("Pay $49.50 USD")
    end
    expect(page).to have_text(I18n.t("settings_billing.one_time_payment.saved_method.title"))
    expect(page).to have_text(I18n.t("settings_billing.one_time_payment.saved_method.other_provider"))
    expect(page).not_to have_text("Preferred payment provider")
    expect(page).to have_css('input[name="one_time_payment[provider]"][value="stripe"]', visible: :all)
  end

  it "shows the saved-method charge in progress instead of payment choices" do
    render_checkout(saved_method_charging: true)
    within("[data-saved-method-charging][role='status']") do
      expect(page).to have_text(I18n.t("settings_billing.one_time_payment.saved_method.charging_body"))
      expect(page).to have_link(I18n.t("settings_billing.payment_methods.refresh_status"), href: urls[:post_url])
    end
    expect(page).not_to have_css('input[name="one_time_payment[provider]"]', visible: :all)
    expect(page).not_to have_css("[data-saved-method-checkout]")
  end

  it "localizes the saved-method checkout without missing translations" do
    I18n.with_locale(:"zh-CN") do
      render_checkout(saved_method: double(provider: "alipay", display_label: nil))
      expect(page).to have_text(I18n.t("settings_billing.one_time_payment.saved_method.title"))
      render_checkout(saved_method_charging: true)
      expect(page).to have_text(I18n.t("settings_billing.one_time_payment.saved_method.charging_title"))
      expect(page).not_to have_css(".translation_missing")
    end
  end

  it "mounts Stripe PaymentIntent checkout without billing setup or save-card" do
    render_checkout(payment_action: {
      kind: :stripe_card, provider: "stripe", publishable_key: "pk_test", client_secret: "pi_secret"
    })
    expect(page).to have_css('[data-controller="payments--stripe-card"]')
    expect(page).to have_css('[data-payments--stripe-card-publishable-key-value="pk_test"]')
    expect(page).to have_css('[data-payments--stripe-card-client-secret-value="pi_secret"]')
    expect(page).to have_css('[data-payments--stripe-card-result-url-value="/12345678/admin/settings/billing/invoices/11"]')
    expect(page).to have_css('[data-payments--stripe-card-target="element"]')
    expect(page).to have_css('[data-payments--stripe-card-target="error"][role="alert"][aria-live="polite"]', visible: :all)
    expect(page).to have_css('[data-action="click->payments--stripe-card#submit"]', text: "Pay $49.50 USD")
    expect(page).not_to have_css('[data-payments--stripe-card-billing-setup-value]')
    expect(page).not_to have_text("Save this card")
    expect(page).not_to have_field("save_card")
    expect(page).to have_button("Verify payment status")
    expect(page).to have_link("Refresh status", href: urls[:post_url])
  end

  it "mounts PayPal Smart Buttons with capture URLs and localized SDK copy" do
    render_checkout(payment_action: {
      kind: :paypal_buttons, provider: "paypal", client_id: "client_abc", paypal_order_id: "ORDER-1"
    })
    expect(page).to have_css('[data-controller="payments--paypal-buttons"]')
    expect(page).to have_css('[data-payments--paypal-buttons-client-id-value="client_abc"]')
    expect(page).to have_css('[data-payments--paypal-buttons-paypal-order-id-value="ORDER-1"]')
    expect(page).to have_css('[data-payments--paypal-buttons-currency-value="USD"]')
    expect(page).to have_css('[data-payments--paypal-buttons-status-url-value="/12345678/admin/settings/billing/invoices/11/one_time_payment/status"]')
    expect(page).to have_css('[data-payments--paypal-buttons-result-url-value="/12345678/admin/settings/billing/invoices/11"]')
    expect(page).to have_css("[data-payments--paypal-buttons-sdk-error-value]")
    expect(page).to have_css("[data-payments--paypal-buttons-cancelled-text-value]")
    expect(page).to have_css("[data-payments--paypal-buttons-error-text-value]")
    expect(page).to have_css('[data-payments--paypal-buttons-target="element"]')
    expect(page).to have_css('[data-payments--paypal-buttons-target="error"][role="alert"]', visible: :all)
    expect(page).to have_text("Secured by PayPal")
  end

  it "renders a server-side QR SVG and wires status polling" do
    render_checkout(payment_action: {
      kind: :qr, provider: "alipay", code_url: "weixin://wxpay/bizpayurl?pr=abc"
    })
    expect(page).to have_css('[data-controller="payments--qr-poll"]')
    expect(page).to have_css('[data-payments--qr-poll-status-url-value="/12345678/admin/settings/billing/invoices/11/one_time_payment/status"]')
    expect(page).to have_css('[data-payments--qr-poll-result-url-value="/12345678/admin/settings/billing/invoices/11"]')
    expect(page).to have_css("[data-payments--qr-poll-status-prefix-value]")
    expect(page).to have_css("[data-payments--qr-poll-status-labels-value]")
    expect(page).to have_text("Scan to pay")
    expect(page).to have_text("Use Alipay (China) to scan the code below")
    expect(page).to have_css("svg")
    expect(page).to have_css('[data-payments--qr-poll-target="status"]', text: "Waiting for payment")
    expect(page.native.to_html).not_to include("api.qrserver.com")
  end

  it "mounts an H5 redirect with a tap-to-continue fallback" do
    render_checkout(payment_action: { kind: :h5, provider: "alipay", url: "https://m.alipay.com/pay" })
    expect(page).to have_css('[data-controller="payments--h5-redirect"][data-payments--h5-redirect-url-value="https://m.alipay.com/pay"]')
    expect(page).to have_text("Redirecting to your payment app")
    expect(page).to have_link("Tap to continue", href: "https://m.alipay.com/pay")
  end

  it "mounts JSAPI completion with provider params" do
    render_checkout(payment_action: {
      kind: :jsapi, provider: "wechat_pay", jsapi_params: { trade_no: "wx-9" }
    })
    expect(page).to have_css('[data-controller="payments--jsapi-invoker"]')
    expect(page).to have_css('[data-payments--jsapi-invoker-provider-value="wechat_pay"]')
    expect(page).to have_css('[data-payments--jsapi-invoker-result-url-value="/12345678/admin/settings/billing/invoices/11"]')
    expect(page.find("[data-payments--jsapi-invoker-params-value]", visible: :all)["data-payments--jsapi-invoker-params-value"]).to include("trade_no")
    expect(page).to have_css(".size-2\\.5.animate-pulse.rounded-full.bg-accent")
    expect(page).to have_text("Completing payment")
  end

  it "shows the empty provider state on the selector card" do
    render_checkout(providers: [])
    expect(page).to have_text("No one-time payment provider is available")
    expect(page).not_to have_css("form")
  end

  it "keeps a provider switcher under an in-flight payment" do
    render_checkout(payment_action: { kind: :stripe_card, provider: "stripe", publishable_key: "pk", client_secret: "pi" })
    expect(page).to have_text("Pay with a different provider")
    expect(page).to have_css(".border-border-strong.ring-border-strong", text: "Credit / Debit Card (Stripe)")
    expect(page).to have_css('input[name="one_time_payment[provider]"][value="paypal"]', visible: :all)
    expect(page).to have_text("Complete payment with your selected provider")
  end

  describe "payment reminder" do
    let(:deadline) { Time.zone.local(2026, 6, 29) }

    it "asks for payment with the amount and the last day to pay online" do
      render_checkout(payable: true, deadline: deadline)
      within("[data-payment-reminder='due'][role='status']") do
        expect(page).to have_css("h2", text: "Complete your payment to activate your plan")
        expect(page).to have_text("$49.50 USD is due on this invoice. Choose a payment option below to pay securely.")
        expect(page).to have_text("Pay by June 29, 2026. After that, this invoice can no longer be paid online.")
        expect(page).not_to have_button("Verify payment status")
      end
    end

    it "names what the payment unlocks for renewal and plan-change invoices" do
      allow(invoice).to receive(:purpose).and_return("renewal")
      render_checkout(payable: true)
      expect(page).to have_css("h2", text: "Complete your payment to renew your plan")
      expect(page).not_to have_text("After that, this invoice can no longer be paid online.")

      allow(invoice).to receive(:purpose).and_return("proration")
      render_checkout(payable: true)
      expect(page).to have_css("h2", text: "Complete your payment to apply your plan change")
    end

    it "tells the admin to finish the checkout that is open" do
      render_checkout(payable: true, deadline: deadline, payment_action: {
        kind: :paypal_buttons, provider: "paypal", client_id: "client_abc", paypal_order_id: "ORDER-1"
      })
      within("[data-payment-reminder='in_progress']") do
        expect(page).to have_css("h2", text: "Finish your payment with PayPal")
        expect(page).to have_text("Your $49.50 USD payment isn't complete until PayPal confirms it.")
      end
    end

    it "warns against paying twice while an earlier attempt awaits confirmation" do
      render_checkout(payable: true, pending_provider: "paypal")
      within("[data-payment-reminder='awaiting_confirmation']") do
        expect(page).to have_css("h2", text: "Your PayPal payment is awaiting confirmation")
        expect(page).to have_text("Verify its status before paying again so you aren't charged twice.")
        expect(page).to have_css("form[action='#{urls[:confirm_url]}'][method='post']")
        expect(page).to have_button("Verify payment status")
      end
    end

    it "stays hidden when the invoice cannot be paid here" do
      render_checkout(deadline: deadline)
      expect(page).not_to have_css("[data-payment-reminder]")
    end

    it "localizes every reminder state in zh-CN" do
      I18n.with_locale(:"zh-CN") do
        render_checkout(payable: true, deadline: deadline)
        expect(page).to have_css("h2", text: "完成付款即可开通套餐")
        expect(page).to have_text("逾期后将无法在线支付此账单")
        render_checkout(payable: true, payment_action: { kind: :stripe_card, provider: "stripe", publishable_key: "pk", client_secret: "pi" })
        expect(page).to have_css("[data-payment-reminder='in_progress']")
        render_checkout(payable: true, pending_provider: "paypal")
        expect(page).to have_text("再次付款前请先核实付款状态")
        expect(page).not_to have_css(".translation_missing")
      end
    end
  end

  describe "renewal authorization" do
    it "renders the authorize_renewal checkbox only for providers in renewal_providers" do
      render_checkout(
        providers: [{ key: "wechat_pay" }, { key: "stripe" }],
        renewal_providers: ["wechat_pay"]
      )
      expect(page).to have_css('input[name="one_time_payment[authorize_renewal]"][value="1"]', visible: :all)
      expect(page).to have_text("Also enable automatic renewal with WeChat Pay (China)")
      expect(page).to have_text("The first payment signs the auto-debit contract")
      wechat_form = page.find('input[name="one_time_payment[provider]"][value="wechat_pay"]', visible: :all).ancestor("form")
      expect(wechat_form).to have_css('input[name="one_time_payment[authorize_renewal]"]', visible: :all)
      stripe_form = page.find('input[name="one_time_payment[provider]"][value="stripe"]', visible: :all).ancestor("form")
      expect(stripe_form).not_to have_css('input[name="one_time_payment[authorize_renewal]"]', visible: :all)
    end

    it "hides the checkbox when renewal_providers is empty" do
      render_checkout(providers: [{ key: "wechat_pay" }])
      expect(page).not_to have_css('input[name="one_time_payment[authorize_renewal]"]', visible: :all)
    end
  end

  it "renders an error alert above the checkout" do
    render_checkout(error_message: "That charge could not be started.")
    expect(page).to have_css('[role="alert"]', text: "That charge could not be started.")
  end

  it "localizes the checkout in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_checkout
      expect(page).to have_text("单次付款")
      expect(page).to have_text("返回账单详情")
      expect(page).to have_text("选择支付服务商")
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
