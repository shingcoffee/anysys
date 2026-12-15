# frozen_string_literal: true

require "rails_helper"
require_relative "../../../../services/billing/partition_b_helpers"

RSpec.describe "admin/settings/billing/subscription/purchase", type: :request do
  include BillingPartitionBHelpers
  include_context "admin records"

  let(:path) { admin_settings_billing_subscription_purchase_path(customer.id) }
  let(:paid) { create(:billing_plan, code: "starter-monthly", name: "Starter", amount_usd: 29, amount_cny: 199) }
  let(:request_key) { SecureRandom.uuid }

  before do
    allow_test_root_transaction
    Billing::Settings.current.update!(collection_mode: "manual")
    create(:billing_plan, :default_plan, trial_days: 7)
    allow(Billing::OneTimeProviders).to receive(:call).and_return(
      [{ key: "stripe", label_key: "comp_payments.gateways.stripe.name", supported_currencies: %w[USD CNY] }]
    )
    allow(Billing::OneTimeProviders).to receive(:options).and_return(
      [{ key: "stripe", label_key: "comp_payments.gateways.stripe.name", supported_currencies: %w[USD CNY], enabled: true },
       { key: "alipay", label_key: "comp_payments.gateways.alipay.name", supported_currencies: %w[CNY], enabled: false }]
    )
  end

  after { Current.reset }

  def payload(**overrides)
    { billing_subscription: { plan_code: paid.code, request_key: request_key }.merge(overrides) }
  end

  def trial = Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id, status: %w[trialing cancelled])
  def purchased = Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id, request_key: request_key)
  def checkout_path = admin_settings_billing_invoice_one_time_payment_path(customer.id, purchased.invoices.sole)
  def methods_path = admin_settings_billing_payment_methods_path(customer.id)

  context "as the tenant admin" do
    before { sign_in admin }

    it "buys a paid plan during the free trial and continues to the one-time payment page" do
      expect(Billing::Activities::StartOneTimePayment).not_to receive(:call)

      post path, params: payload

      invoice = purchased.invoices.sole
      expect(response).to redirect_to(admin_settings_billing_invoice_one_time_payment_path(customer.id, invoice))
      expect(purchased).to have_attributes(status: "pending", billing_plan_id: paid.id)
      expect(invoice).to be_open
      expect(trial.status).to eq("cancelled")
      expect(response.headers["Cache-Control"]).to include("no-store")
    end

    it "reaches checkout after the free trial has ended" do
      customer
      travel 8.days

      post path, params: payload

      expect(response).to redirect_to(checkout_path)
    end

    context "when invoices are collected from the saved payment method" do
      before { Billing::Settings.current.update!(collection_mode: "gateway") }

      it "goes straight to the one-time payment page when the default method can collect the invoice" do
        create(:billing_payment_method, :active, customer: customer)
        allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)

        post path, params: payload

        expect(response).to redirect_to(checkout_path)
        expect(session[:billing_checkout]).to be_nil
      end

      it "sets up a payment method first, then returns to the one-time payment page once it is ready" do
        post path, params: payload

        expect(response).to redirect_to(methods_path)
        expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.billing.checkout.add_payment_method"))

        get methods_path
        expect(response).to have_http_status(:ok)

        create(:billing_payment_method, :active, customer: customer)
        allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)
        get methods_path

        expect(response).to redirect_to(checkout_path)
        expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.billing.checkout.method_ready"))
        get methods_path
        expect(response).to have_http_status(:ok)
      end

      it "returns to checkout from the authorization page once the new method is active" do
        post path, params: payload
        method = create(:billing_payment_method, :active, customer: customer)
        allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)

        get authorization_admin_settings_billing_payment_method_path(customer.id, method)

        expect(response).to redirect_to(checkout_path)
      end

      it "forgets the checkout once its invoice is no longer payable" do
        post path, params: payload
        purchased.invoices.sole.update_columns(status: "void")
        create(:billing_payment_method, :active, customer: customer)
        allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)

        get methods_path

        expect(response).to have_http_status(:ok)
        expect(session[:billing_checkout]).to be_nil
      end
    end

    it "resumes checkout for a replayed request instead of enrolling twice" do
      post path, params: payload
      post path, params: payload

      expect(response).to redirect_to(admin_settings_billing_invoice_one_time_payment_path(customer.id, purchased.invoices.sole))
      expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).count).to eq(2)
    end

    it "re-renders the checkout with the error for an unknown plan or coupon" do
      expect(Billing::Activities::Purchase).not_to receive(:call)

      post path, params: payload(plan_code: "nope", coupon_code: "MISSING")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(CGI.escapeHTML(I18n.t("admin_settings.errors.validations.coupon_not_found")))
      expect(trial.status).to eq("trialing")
    end

    it "refuses a malformed request key" do
      post path, params: payload(request_key: "not-a-uuid")
      expect(response).to have_http_status(:unprocessable_entity)
      expect(trial.status).to eq("trialing")
    end

    it "does not replace a paid subscription" do
      trial.update!(billing_plan_id: paid.id, status: "active", amount_cents: 2_900, trial_end: nil,
        plan_snapshot: Billing::PlanChangePolicy.snapshot(plan: paid, currency: "USD"))
      pro = create(:billing_plan, code: "pro-monthly", amount_usd: 99, amount_cny: 699)

      post path, params: payload(plan_code: pro.code)

      expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
      expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.subscriptions.unchanged"))
      expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).sole.status).to eq("active")
    end

    it "offers Purchase checkout on the subscription page during the trial" do
      paid
      get admin_settings_billing_subscription_path(customer.id)
      document = Nokogiri::HTML(response.body)
      card = document.at_css("li[data-plan-code='starter-monthly']")
      expect(card.text).to include(I18n.t("settings_billing.subscription.plan_cards.purchase"))
      expect(card.text).not_to include(I18n.t("settings_billing.subscription.review_change"))
      form = card.at_css("form[action='#{path}']")
      expect(form.at_css("input[name='billing_subscription[plan_code]'][value='starter-monthly']")).to be_present
      expect(form.at_css("input[name='billing_subscription[provider]']")).to be_nil
    end
  end

  it "denies another tenant's admin" do
    other = create(:customer)
    sign_in create(:user, :admin, customer: other)
    expect(Billing::Activities::Purchase).not_to receive(:call)
    post path, params: payload
    expect(response).to have_http_status(:forbidden).or have_http_status(:found)
  end

  it "denies members" do
    sign_in create(:user, :member, customer: customer)
    expect(Billing::Activities::Purchase).not_to receive(:call)
    post path, params: payload
    expect(response).to have_http_status(:forbidden).or have_http_status(:found)
  end
end
