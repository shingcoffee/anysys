# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::CheckoutComponent, type: :component do
  let(:plan) { build(:billing_plan, code: "starter-monthly", name: "Starter") }
  let(:invoice) { build_stubbed(:billing_invoice, status: "open", paid_at: nil) }
  let(:stripe) { Billing::CheckoutOptions::Option.new(key: "stripe", one_time: true, renewal: nil, payment_method: nil) }

  def quote(**overrides)
    Billing::CheckoutQuote.new(plan_name: "Starter", interval: "monthly", currency: "USD", trial_days: 0,
                               subtotal_cents: 2_900, discount_cents: 0, tax_cents: 0, total_cents: 2_900,
                               renewal_cents: 2_900, renews_at: Time.zone.local(2027, 1, 16), **overrides)
  end

  def render_checkout(**options)
    render_inline described_class.new(customer_id: 12345678, quote: quote, **options)
  end

  def stage = page.find("[data-checkout-stage]")["data-checkout-stage"]

  it "reviews a new order and places it with the chosen payment method" do
    render_checkout(plan: plan, options: [stripe], request_key: "rk-1", coupon_code: "TENOFF")

    expect(stage).to eq("choose")
    expect(page).to have_css("li[aria-current='step']", text: I18n.t("settings_billing.checkout.steps.review"))
    form = page.find("form[action='/12345678/admin/settings/billing/checkouts'][method='post']")
    expect(form).to have_css("input[name='checkout[plan_code]'][value='starter-monthly']", visible: :all)
    expect(form).to have_css("input[name='checkout[coupon_code]'][value='TENOFF']", visible: :all)
    expect(form).to have_css("input[name='checkout[request_key]'][value='rk-1']", visible: :all)
    expect(page).to have_button(I18n.t("settings_billing.checkout.pay_amount", amount: "$29.00 USD"))
    expect(page).to have_link(I18n.t("settings_billing.checkout.back_to_plans"), href: "/12345678/admin/settings/billing/subscription")
    expect(page).not_to have_button(I18n.t("settings_billing.checkout.cancel"))
  end

  it "labels a free trial order" do
    render_checkout(quote: quote(trial_days: 14, total_cents: 0), plan: plan)
    expect(page).to have_button(I18n.t("settings_billing.checkout.start_trial"))
  end

  it "pays an issued checkout another way, shows its deadline and lets an idle one be cancelled" do
    render_checkout(invoice: invoice, options: [stripe], request_key: "rk-2", deadline: Time.zone.local(2027, 1, 1), abandonable: true)

    expect(stage).to eq("choose")
    expect(page).to have_css("li[aria-current='step']", text: I18n.t("settings_billing.checkout.steps.pay"))
    expect(page).to have_css("form[action='/12345678/admin/settings/billing/checkouts/#{invoice.id}'] input[name='_method'][value='patch']", visible: :all)
    expect(page.find("[data-checkout-deadline]")).to have_text("January 01, 2027")
    expect(page).to have_css("form[action='/12345678/admin/settings/billing/checkouts/#{invoice.id}'] input[name='_method'][value='delete']", visible: :all)
    expect(page).to have_css("form[data-turbo-confirm='#{I18n.t('settings_billing.checkout.cancel_confirm')}']")
  end

  it "mounts the started payment with verification and other ways to pay" do
    render_checkout(invoice: invoice, options: [stripe],
                    payment_action: { kind: :qr, provider: "alipay", code_url: "https://qr.alipay.com/x", out_trade_no: "T1" })

    expect(stage).to eq("complete")
    expect(page).to have_css("[data-payment-action='qr']")
    expect(page).to have_css("[data-payments--qr-poll-status-url-value='/12345678/admin/settings/billing/checkouts/#{invoice.id}/status?out_trade_no=T1']")
    expect(page).to have_css("[data-payments--qr-poll-result-url-value='http://test.host/12345678/admin/settings/billing/checkouts/#{invoice.id}']")
    expect(page).to have_css("form[action='/12345678/admin/settings/billing/checkouts/#{invoice.id}/confirm']")
    expect(page).to have_css("details summary", text: I18n.t("settings_billing.checkout.pay_another_way"))
    expect(page).not_to have_button(I18n.t("settings_billing.checkout.cancel"))
  end

  it "continues saving a payment method at its provider and confirms it on return" do
    method = build_stubbed(:billing_payment_method, provider: "paypal", status: "pending")
    render_checkout(invoice: invoice, authorizing_method: method,
                    authorization_action: { kind: :redirect, url: "https://www.paypal.com/approve" })

    expect(stage).to eq("authorize")
    paypal = I18n.t("settings_billing.payment_methods.providers.paypal")
    expect(page).to have_link(I18n.t("settings_billing.checkout.authorize.continue", provider: paypal), href: "https://www.paypal.com/approve")
    expect(page).to have_css("form[action='/12345678/admin/settings/billing/checkouts/#{invoice.id}/authorization']")
  end

  it "confirms a Stripe card setup through the checkout without a separate finish step" do
    method = build_stubbed(:billing_payment_method, provider: "stripe", status: "pending")
    render_checkout(invoice: invoice, authorizing_method: method,
                    authorization_action: { kind: :stripe_setup, publishable_key: "pk", client_secret: "seti" })

    expect(page.find('[data-controller="payments--stripe-card"]')["data-payments--stripe-card-confirmation-url-value"])
      .to eq("/12345678/admin/settings/billing/checkouts/#{invoice.id}/authorization")
    expect(page).to have_button(I18n.t("settings_billing.checkout.pay_amount", amount: "$29.00 USD"))
    expect(page).not_to have_button(I18n.t("settings_billing.checkout.authorize.finish", amount: "$29.00 USD"))
  end

  it "waits while a saved method is being charged or a provider has not confirmed" do
    render_checkout(invoice: invoice, saved_method_charging: true, deadline: Time.zone.local(2027, 1, 1))
    expect(stage).to eq("processing")
    expect(page).not_to have_css("[data-checkout-deadline]")

    render_checkout(invoice: invoice, pending_provider: "paypal")
    expect(stage).to eq("awaiting")
    expect(page).to have_css("form[action='/12345678/admin/settings/billing/checkouts/#{invoice.id}/confirm']")
  end

  it "confirms a paid checkout" do
    paid = build_stubbed(:billing_invoice, status: "paid", paid_at: Time.zone.local(2026, 12, 16))
    render_checkout(invoice: paid)

    expect(stage).to eq("done")
    expect(page.all("li span.bg-accent").size).to eq(2)
    expect(page).to have_text(I18n.t("settings_billing.checkout.done.title", plan: "Starter"))
    expect(page).to have_text("December 16, 2026")
    expect(page).to have_link(I18n.t("settings_billing.checkout.done.view_invoice"), href: "/12345678/admin/settings/billing/invoices/#{paid.id}")
    expect(page).to have_link(I18n.t("settings_billing.checkout.done.go_to_subscription"))
  end

  it "renders zh-CN without missing translations" do
    I18n.with_locale(:"zh-CN") { render_checkout(plan: plan, options: [stripe]) }
    expect(page.native.to_html).not_to include("translation missing")
    expect(page).not_to have_css(".translation_missing")
  end
end
