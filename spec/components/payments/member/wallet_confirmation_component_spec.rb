# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Member::WalletConfirmationComponent, type: :component do
  let(:payment_method) do
    Payments::PaymentMethod.new(
      brand: "paypal", last4: nil, exp_month: nil, exp_year: nil,
      psp_payment_method_id: "paypal_ba_1"
    )
  end
  let(:confirm_url) { "/99/member/payments/payment_methods/wallets/confirmation" }
  let(:back_url) { "/99/member/payments/payment_methods" }
  let(:provider_name) { "PayPal" }

  def render_page(status:, method: payment_method, name: provider_name)
    render_inline described_class.new(
      payment_method: method, provider_name: name, status: status,
      confirm_url: confirm_url, back_url: back_url
    )
  end

  it "renders a success alert and back link when saved" do
    render_page(status: :saved)
    expect(page).to have_css("[data-wallet-confirmation-status='saved']")
    expect(page).to have_text("PayPal account saved")
    expect(page).to have_text("Your PayPal account is ready for checkout and recurring payments.")
    expect(page).to have_link(I18n.t("common.actions.back"), href: back_url)
    expect(page).not_to have_button("Check again")
  end

  it "renders a pending alert with a POST check-again button" do
    render_page(status: :pending)
    expect(page).to have_text("Waiting for PayPal to confirm this account.")
    expect(page).to have_css("form[action='#{confirm_url}'][method='post']")
    expect(page).to have_button("Check again")
    expect(page).to have_link(I18n.t("common.actions.back"), href: back_url)
  end

  it "renders an error alert when failed" do
    render_page(status: :failed)
    expect(page).to have_text("PayPal could not be saved")
    expect(page).to have_text("We could not save your PayPal account. Go back and try again.")
    expect(page).to have_link(I18n.t("common.actions.back"), href: back_url)
    expect(page).not_to have_button("Check again")
  end

  it "interpolates a different provider name" do
    render_page(status: :saved, name: "Stub Wallet")
    expect(page).to have_text("Stub Wallet account saved")
    expect(page).to have_text("Your Stub Wallet account is ready for checkout and recurring payments.")
  end

  it "localizes pending copy in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_page(status: :pending)
      expect(page).to have_text(I18n.t("comp_payments.member.wallet.pending_body", provider: provider_name))
      expect(page).to have_button(I18n.t("comp_payments.member.wallet.check_again"))
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
