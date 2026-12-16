# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::CheckoutSummaryComponent, type: :component do
  def quote(**overrides)
    Billing::CheckoutQuote.new(plan_name: "Starter", interval: "monthly", currency: "USD", trial_days: 0,
                               subtotal_cents: 2_900, discount_cents: 0, tax_cents: 0, total_cents: 2_900,
                               renewal_cents: 2_900, renews_at: Time.zone.local(2027, 1, 16), **overrides)
  end

  def render_summary(**options)
    render_inline described_class.new(quote: quote, customer_id: 12345678, **options)
  end

  it "shows the plan, what is due today and when it renews" do
    render_summary
    expect(page).to have_text("Starter")
    expect(page.find("[data-checkout-total]").text).to eq("$29.00 USD")
    expect(page).to have_text("Renews on January 16, 2027 at $29.00 USD / month.")
    expect(page).not_to have_css("[data-checkout-discount]")
  end

  it "words the yearly renewal price as one phrase in each language" do
    render_inline described_class.new(quote: quote(interval: "yearly"), customer_id: 12345678)
    expect(page).to have_text("$29.00 USD / year.")

    I18n.with_locale(:"zh-CN") do
      render_inline described_class.new(quote: quote(interval: "yearly"), customer_id: 12345678)
      expect(page).to have_text("/年")
      expect(page).not_to have_text(" /年")
      expect(page).not_to have_css(".translation_missing")
    end
  end

  it "takes a coupon before the order is placed and shows the applied discount" do
    render_inline described_class.new(quote: quote(discount_cents: 290, total_cents: 2_610), customer_id: 12345678,
                                      plan_code: "starter-monthly", coupon_code: "TENOFF")
    form = page.find("form[action='/12345678/admin/settings/billing/checkouts/new'][method='get']")
    expect(form).to have_field("coupon", with: "TENOFF")
    expect(form).to have_css("input[type=hidden][name=plan][value='starter-monthly']", visible: :all)
    expect(page.find("[data-checkout-discount]")).to have_text("TENOFF")
    expect(page).to have_text(I18n.t("settings_billing.checkout.coupon_applied", code: "TENOFF"))
    expect(page).to have_link(I18n.t("common.actions.remove"), href: "/12345678/admin/settings/billing/checkouts/new?plan=starter-monthly")
  end

  it "explains an invalid coupon in place" do
    render_summary(plan_code: "starter-monthly", coupon_code: "NOPE", coupon_errors: ["is not valid"])
    expect(page).to have_css("#checkout_coupon[aria-invalid='true'][aria-describedby='checkout_coupon_error']")
    expect(page).to have_css("#checkout_coupon_error[role=alert]", text: "is not valid")
    expect(page).not_to have_text(I18n.t("settings_billing.checkout.coupon_applied", code: "NOPE"))
  end

  it "hides coupon entry once the order is placed" do
    render_summary
    expect(page).not_to have_field("coupon")
  end

  it "presents a free trial as nothing due today" do
    render_inline described_class.new(quote: quote(trial_days: 14, total_cents: 0), customer_id: 12345678, replaces_trial: true)
    expect(page.find("[data-checkout-total]").text).to eq("$0.00 USD")
    expect(page).to have_text(I18n.t("settings_billing.checkout.trial_days", count: 14))
    expect(page).to have_text(I18n.t("settings_billing.subscription.checkout.trial_note"))
  end

  it "renders zh-CN without missing translations" do
    I18n.with_locale(:"zh-CN") { render_summary(plan_code: "starter-monthly") }
    expect(page).not_to have_css(".translation_missing")
    expect(page.native.to_html).not_to include("translation missing")
  end
end
