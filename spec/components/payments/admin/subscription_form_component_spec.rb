# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Admin::SubscriptionFormComponent, type: :component do
  let(:member) { double("user", id: 7, email: "ada@example.com", display_name: "Ada Lovelace") }
  let(:url) { "/99/admin/modules/payments/subscriptions" }
  let(:back_url) { "/99/admin/modules/payments/subscriptions" }
  let(:card_gateway) do
    Class.new(Payments::Gateways::Base) do
      def self.key = "stub_card"
      def self.display_name = "Stub Card"
      def self.member_recurring_flow = :card_vault
      def self.recurring_cycles = %w[weekly yearly]
      def self.supported_currencies = %w[eur gbp]
    end
  end
  let(:wallet_gateway) do
    Class.new(Payments::Gateways::Base) do
      def self.key = "stub_wallet"
      def self.display_name = "Stub Wallet"
      def self.member_recurring_flow = :wallet
      def self.recurring_cycles = %w[monthly]
      def self.supported_currencies = %w[usd]
    end
  end
  let(:agreement_gateway) do
    Class.new(Payments::Gateways::Base) do
      def self.key = "stub_agreement"
      def self.display_name = "Stub Agreement"
      def self.member_recurring_flow = :pay_and_sign
      def self.recurring_cycles = %w[monthly]
      def self.supported_currencies = %w[cny]
      def self.live_agreements_per_member = 1
    end
  end
  let(:unlimited_agreement_gateway) do
    Class.new(Payments::Gateways::Base) do
      def self.key = "stub_agreement_open"
      def self.display_name = "Stub Agreement Open"
      def self.member_recurring_flow = :pay_and_sign
      def self.recurring_cycles = %w[monthly]
      def self.supported_currencies = %w[cny]
      def self.live_agreements_per_member = nil
    end
  end
  let(:providers) { [card_gateway, wallet_gateway, agreement_gateway] }
  let(:visa) do
    Payments::PaymentMethod.new(
      id: 11, customer_id: 99, user_id: 7, provider: "stub_card", brand: "visa",
      last4: "4242", exp_month: 12, exp_year: 2027, status: "active",
      psp_payment_method_id: "pm_visa"
    )
  end

  def render_form(**options)
    render_inline described_class.new(
      url: url, back_url: back_url, members: [member], providers: providers, **options
    )
  end

  describe "step :choose" do
    it "renders a GET form with member and provider selects" do
      render_form(step: :choose)
      expect(page).to have_css("form[action='#{url}'][method='get']")
      expect(page).to have_select("user_id", with_options: ["Ada Lovelace (ada@example.com)"])
      expect(page).to have_select("provider", with_options: ["Stub Card", "Stub Wallet", "Stub Agreement"])
      expect(page).to have_button(I18n.t("common.actions.continue"))
      expect(page).to have_link(I18n.t("common.actions.back"), href: back_url)
      expect(page).to have_css("[data-subscription-form-step='choose']")
    end

    it "preselects the chosen member and provider" do
      render_form(step: :choose, selected_user: member, selected_provider: wallet_gateway)
      expect(page).to have_select("user_id", selected: "Ada Lovelace (ada@example.com)")
      expect(page).to have_select("provider", selected: "Stub Wallet")
    end
  end

  describe "step :details — token providers" do
    it "posts subscription fields including a payment method for a card_vault gateway" do
      render_form(step: :details, selected_user: member, selected_provider: card_gateway, payment_methods: [visa])
      expect(page).to have_css("form[action='#{url}'][method='post']")
      expect(page).to have_css('input[name="subscription[user_id]"][value="7"]', visible: :all)
      expect(page).to have_css('input[name="subscription[provider]"][value="stub_card"]', visible: :all)
      expect(page).to have_field("subscription[plan_name]")
      expect(page).to have_field("subscription[amount]")
      expect(page).to have_select("subscription[currency]", with_options: %w[EUR GBP])
      expect(page).to have_select("subscription[cycle]", with_options: %w[Weekly Yearly])
      expect(page.find("#subscription_cycle").all("option").map(&:text)).not_to include("Monthly")
      expect(page).to have_select("subscription[payment_method_id]", with_options: ["Visa •••• 4242"])
      expect(page).to have_button("Create subscription")
      expect(page).not_to have_text("pays the first period")
    end

    it "shows a payment method select for a wallet-flow gateway" do
      paypal_method = Payments::PaymentMethod.new(
        id: 12, customer_id: 99, user_id: 7, provider: "stub_wallet", brand: "paypal",
        last4: nil, exp_month: nil, exp_year: nil, status: "active",
        psp_payment_method_id: "ba_wallet"
      )
      render_form(step: :details, selected_user: member, selected_provider: wallet_gateway,
                  payment_methods: [paypal_method])
      expect(page).to have_select("subscription[payment_method_id]", with_options: ["PayPal"])
      expect(page).not_to have_text("pays the first period")
    end

    it "shows an alert when a token provider has no saved payment methods" do
      render_form(step: :details, selected_user: member, selected_provider: wallet_gateway, payment_methods: [])
      expect(page).to have_text("This member has no saved payment method for this provider")
      expect(page).not_to have_select("subscription[payment_method_id]")
    end
  end

  describe "step :details — agreement providers" do
    it "shows the agreement note, limit, and cycles/currencies from the class" do
      render_form(step: :details, selected_user: member, selected_provider: agreement_gateway)
      expect(page).to have_text("The member pays the first period and authorizes automatic renewal on their own page.")
      expect(page).to have_text("The member can have at most 1 live subscriptions with this provider.")
      expect(page).to have_select("subscription_currency", with_options: ["CNY"])
      expect(page).to have_select("subscription_cycle", with_options: ["Monthly"])
      expect(page.find("#subscription_cycle").all("option").map(&:text)).not_to include("Yearly")
      expect(page).not_to have_select("subscription[payment_method_id]")
    end

    it "omits the live-agreement limit when the gateway does not cap them" do
      render_form(step: :details, selected_user: member, selected_provider: unlimited_agreement_gateway)
      expect(page).to have_text("The member pays the first period and authorizes automatic renewal on their own page.")
      expect(page).not_to have_text("live subscriptions with this provider")
    end
  end

  it "renders a summary and inline field errors" do
    record = Payments::Subscription.new
    record.errors.add(:plan_name, "can't be blank")
    render_form(step: :details, selected_user: member, selected_provider: card_gateway,
                payment_methods: [visa], errors: record.errors, values: { plan_name: "" })
    expect(page).to have_css("[role='alert']", text: "Please fix the following errors")
    expect(page).to have_text("can't be blank")
    expect(page).to have_css("#subscription_plan_name_error", text: "can't be blank")
  end

  it "localizes the agreement details step in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_form(step: :details, selected_user: member, selected_provider: agreement_gateway)
      expect(page).to have_text(I18n.t("comp_payments.admin.subscriptions.form.agreement_note"))
      expect(page).to have_text(I18n.t("comp_payments.admin.subscriptions.form.agreement_limit", count: 1))
      expect(page).to have_button(I18n.t("comp_payments.admin.subscriptions.form.create"))
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
