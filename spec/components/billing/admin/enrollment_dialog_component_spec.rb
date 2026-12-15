# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::EnrollmentDialogComponent, type: :component do
  let(:plan) { build(:billing_plan, code: "pro", name: "Pro", description: "Team workspace", amount_usd: 99, amount_cny: 699) }
  let(:key) { "987b603e-cb63-4b40-a8b5-5fc5db7e5aa8" }
  let(:catalog) do
    double(
      "catalog",
      enrollment_open?: false,
      currency: "USD",
      checkout_tax_bps: 0,
      free_trial_subscription?: false,
      customer_id: 12345678,
      request_key: key,
      coupon_code_value: nil,
      field_options: { aria: { invalid: false, describedby: nil } },
      field_error: nil
    )
  end

  def render_dialog(**overrides)
    overrides.each { |name, value| allow(catalog).to receive(name).and_return(value) }
    render_inline described_class.new(plan: plan, catalog: catalog)
  end

  def dialog = page.find("dialog#subscribe-plan-pro", visible: :all)

  it "opens checkout from a Purchase button and posts to the purchase endpoint" do
    render_dialog
    expect(page).to have_css("button[data-action='modal-dialog#open'][aria-controls='subscribe-plan-pro']", text: "Purchase")
    expect(page).to have_css('[data-controller="modal-dialog"][data-modal-dialog-open-value="false"]')
    expect(dialog).to have_css("h2", text: "Purchase Pro", visible: :all)
    expect(dialog).to have_css("*", text: "Team workspace", visible: :all)
    form = dialog.find("form[action='/12345678/admin/settings/billing/subscription/purchase'][method='post']", visible: :all)
    expect(form["data-turbo"]).to eq("false")
    expect(form).to have_css('input[name="billing_subscription[plan_code]"][value="pro"]', visible: :all)
    expect(form).to have_css("input[name='billing_subscription[request_key]'][value='#{key}']", visible: :all)
    expect(form).to have_button("Continue to payment", visible: :all)
  end

  it "summarizes the charge due today and the renewal date" do
    travel_to Time.zone.local(2026, 12, 15, 12) do
      render_dialog
      expect(dialog).to have_css("*", text: "Pro · Monthly", visible: :all)
      expect(dialog).to have_css("*", text: "Due today", visible: :all)
      expect(dialog).to have_css("*", text: "$99.00 USD", visible: :all)
      expect(dialog).to have_css("*", text: I18n.l(Date.new(2027, 1, 15), format: :long), visible: :all)
      expect(dialog).not_to have_css("*", text: "Tax", visible: :all)
    end
  end

  it "adds tax to the total when the platform charges it" do
    render_dialog(checkout_tax_bps: 1_000)
    expect(dialog).to have_css("*", text: "Tax", visible: :all)
    expect(dialog).to have_css("*", text: "$9.90 USD", visible: :all)
    expect(dialog).to have_css("*", text: "$108.90 USD", visible: :all)
  end

  it "leaves the payment choice to the checkout page" do
    render_dialog
    expect(dialog).not_to have_css("input[name='billing_subscription[provider]']", visible: :all)
    expect(dialog).to have_button("Continue to payment", visible: :all)
  end

  it "warns that purchasing ends a running free trial" do
    render_dialog(free_trial_subscription?: true)
    expect(dialog).to have_css("*", text: I18n.t("settings_billing.subscription.checkout.trial_note"), visible: :all)
  end

  it "opens the dialog on a 422 enrollment error" do
    render_dialog(enrollment_open?: true, coupon_code_value: "INVALID",
      field_options: { aria: { invalid: true, describedby: "billing_subscription_coupon_code_error" } })
    expect(page).to have_css('[data-controller="modal-dialog"][data-modal-dialog-open-value="true"]')
    expect(page).to have_field("billing_subscription[coupon_code]", with: "INVALID", visible: :all)
  end

  it "localizes trigger and dialog copy without missing translations" do
    I18n.with_locale(:"zh-CN") do
      render_dialog(free_trial_subscription?: true)
      expect(page).to have_button(I18n.t("settings_billing.subscription.plan_cards.purchase"))
      expect(dialog).to have_css("h2", text: I18n.t("settings_billing.subscription.checkout.title", plan: "Pro"), visible: :all)
      expect(dialog).to have_button(I18n.t("settings_billing.subscription.checkout.continue"), visible: :all)
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
