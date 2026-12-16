# frozen_string_literal: true

require "rails_helper"
require_relative "../../../../services/billing/partition_b_helpers"

RSpec.describe "admin/settings/billing/checkouts", type: :request do
  include BillingPartitionBHelpers
  include_context "admin records"

  let(:paid) { create(:billing_plan, code: "starter-monthly", name: "Starter", amount_usd: 29, amount_cny: 199) }
  let(:request_key) { SecureRandom.uuid }
  let(:new_path) { new_admin_settings_billing_checkout_path(customer.id, plan: paid.code) }
  let(:create_path) { admin_settings_billing_checkouts_path(customer.id) }

  before do
    allow_test_root_transaction
    Billing::Settings.current.update!(collection_mode: "manual")
    create(:billing_plan, :default_plan, trial_days: 7)
    platform = ensure_platform_customer
    Payments::PlatformGateway.for_provider("stripe").update!(available: true)
    Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: platform.id, provider: "stripe", mode: "sandbox") ||
      create(:payment_merchant_account, :stripe, customer: platform)
    offer_one_time("stripe")
  end

  after { Current.reset }

  def offer_one_time(*keys)
    allow(Billing::OneTimeProviders).to receive(:call).and_return(
      keys.map { |key| { key: key, label_key: "comp_payments.gateways.#{key}.name", supported_currencies: %w[USD CNY] } }
    )
  end

  def offer_renewal(key, setup_kind)
    allow(Billing::AvailableProviders).to receive(:call).and_return(
      [{ key: key, label_key: "comp_payments.gateways.#{key}.name", setup_kind: setup_kind, supported_currencies: %w[USD CNY] }]
    )
  end

  def place_order(**overrides)
    post create_path, params: { checkout: { plan_code: paid.code, request_key: request_key, payment: "stripe" }.merge(overrides) }
  end

  def trial = Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id, status: %w[trialing cancelled])
  def purchased = Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id, request_key: request_key)
  def invoice = purchased.invoices.sole
  def checkout_path = admin_settings_billing_checkout_path(customer.id, invoice)
  def page = Nokogiri::HTML(response.body)

  context "as the tenant admin" do
    before { sign_in admin }

    describe "GET new" do
      it "shows the order summary and the ways to pay without enrolling" do
        expect { get new_path }.not_to change(Billing::Subscription, :count)

        expect(response).to have_http_status(:ok)
        expect(response.headers["Cache-Control"]).to include("no-store")
        expect(response.headers["Referrer-Policy"]).to eq("same-origin")
        expect(page.at_css("[data-checkout-stage='choose']")).to be_present
        expect(page.at_css("[data-checkout-total]").text).to eq("$29.00 USD")
        expect(page.at_css("form[action='#{create_path}'] input[name='checkout[plan_code]'][value='starter-monthly']")).to be_present
        expect(page.at_css("input[type=radio][name='checkout[payment]'][value='stripe'][checked]")).to be_present
        expect(response.body).to include(I18n.t("settings_billing.subscription.checkout.trial_note"))
        expect(response.body).to include(I18n.t("settings_billing.checkout.pay_amount", amount: "$29.00 USD"))
      end

      it "previews a valid coupon and explains an invalid one" do
        create(:billing_coupon, code: "TENOFF", percent_off: 10)

        get new_admin_settings_billing_checkout_path(customer.id, plan: paid.code, coupon: "TENOFF")
        expect(page.at_css("[data-checkout-discount]")).to be_present
        expect(page.at_css("[data-checkout-total]").text).to eq("$26.10 USD")
        expect(page.at_css("input[name='checkout[coupon_code]'][value='TENOFF']")).to be_present

        get new_admin_settings_billing_checkout_path(customer.id, plan: paid.code, coupon: "MISSING")
        expect(response.body).to include(CGI.escapeHTML(I18n.t("admin_settings.errors.validations.coupon_not_found")))
        expect(page.at_css("[data-checkout-discount]")).to be_nil
        expect(page.at_css("[data-checkout-total]").text).to eq("$29.00 USD")
      end

      it "sends the admin back to the plans for a plan that cannot be bought" do
        get new_admin_settings_billing_checkout_path(customer.id, plan: "nope")
        expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
        expect(flash[:alert]).to eq(I18n.t("settings_billing.checkout.unavailable"))

        get new_admin_settings_billing_checkout_path(customer.id, plan: Billing::Plan.find_by!(trial_days: 7).code)
        expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
      end

      it "does not sell a second plan to a paid subscriber" do
        trial.update!(billing_plan_id: paid.id, status: "active", amount_cents: 2_900, trial_end: nil,
                      plan_snapshot: Billing::PlanChangePolicy.snapshot(plan: paid, currency: "USD"))
        pro = create(:billing_plan, code: "pro-monthly", amount_usd: 99, amount_cny: 699)

        get new_admin_settings_billing_checkout_path(customer.id, plan: pro.code)

        expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
      end

      it "resumes an unpaid checkout instead of starting another" do
        stub_charge
        place_order

        get new_admin_settings_billing_checkout_path(customer.id, plan: paid.code)

        expect(response).to redirect_to(checkout_path)
      end

      it "is linked from the plan card during the free trial" do
        paid
        get admin_settings_billing_subscription_path(customer.id)
        card = page.at_css("li[data-plan-code='starter-monthly']")
        expect(card.at_css("a[href='#{new_path}']").text).to eq(I18n.t("settings_billing.subscription.plan_cards.purchase"))
      end
    end

    describe "POST create" do
      def stub_charge(payload: { "client_secret" => "pi_checkout_secret" })
        allow(Payments::Gateway).to receive(:charge).and_return(prepay_payload: payload, psp_transaction_id: "pi_checkout")
      end

      it "places the order and starts the chosen one-time payment on the checkout page" do
        stub_charge
        expect(Billing::FinalizeInvoiceJob).not_to receive(:perform_later)

        place_order

        expect(response).to redirect_to(checkout_path)
        expect(purchased).to have_attributes(status: "pending", billing_plan_id: paid.id)
        expect(invoice).to be_open
        expect(trial.status).to eq("cancelled")
        expect(invoice.collection_attempts.sole.payment.provider).to eq("stripe")

        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(page.at_css("[data-checkout-stage='complete']")).to be_present
        expect(page.at_css("[data-payment-action='stripe_card']")).to be_present
        expect(response.body).to include("pi_checkout_secret")
      end

      it "asks for a payment method before enrolling" do
        expect(Billing::Activities::Purchase).not_to receive(:call)

        place_order(payment: "")

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include(I18n.t("settings_billing.checkout.choose_payment"))
        expect(trial.status).to eq("trialing")
      end

      it "refuses an unknown coupon or a malformed request key" do
        expect(Billing::Activities::Purchase).not_to receive(:call)

        place_order(coupon_code: "MISSING")
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include(CGI.escapeHTML(I18n.t("admin_settings.errors.validations.coupon_not_found")))

        place_order(request_key: "not-a-uuid")
        expect(response).to have_http_status(:unprocessable_entity)
        expect(trial.status).to eq("trialing")
      end

      it "resumes the checkout for a replayed order instead of enrolling twice" do
        stub_charge
        place_order
        place_order

        expect(response).to redirect_to(checkout_path)
        expect(Billing::Subscription.unscoped_by_tenant.where(customer_id: customer.id).count).to eq(2)
      end

      context "when renewals are collected automatically" do
        before { Billing::Settings.current.update!(collection_mode: "gateway") }

        it "charges the default saved method right away" do
          method = create(:billing_payment_method, :active, customer: customer, provider: "stripe")
          offer_renewal("stripe", :stripe_setup)
          allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)
          allow(Billing::Activities::CollectInvoice).to receive(:call) do |invoice:, trigger:|
            expect(trigger).to eq(:recovery)
            Billing::Result.new(status: :succeeded, invoice: invoice)
          end

          get new_path
          expect(page.at_css("input[name='checkout[payment]'][value='saved'][checked]")).to be_present

          place_order(payment: "saved")

          expect(response).to redirect_to(checkout_path)
          expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.billing.collection.succeeded"))
          expect(method.reload.is_default).to be(true)
        end

        it "saves a redirect provider for renewals, returns to the checkout and charges it" do
          offer_one_time("paypal")
          offer_renewal("paypal", :redirect)
          method = create(:billing_payment_method, customer: customer, provider: "paypal")
          approval = "https://www.sandbox.paypal.com/agreements/approve?ba_token=BA-1"
          allow(Payments::Gateways.for("paypal")).to receive(:redirect_url_allowed?).with(approval).and_return(true)
          allow(Billing::Activities::SetUpPaymentMethod).to receive(:call).and_return(
            Billing::Result.new(status: :authorization_required, payment_method: method, action: { kind: :redirect, url: approval })
          )

          place_order(payment: "paypal")

          expect(response).to redirect_to(approval)
          expect(session[:billing_checkout]).to include("invoice_id" => invoice.id, "payment_method_id" => method.id)

          get authorization_admin_settings_billing_payment_method_path(customer.id, method)
          expect(response).to redirect_to(checkout_path)

          allow(Billing::PaymentAuthorization).to receive(:action_for).and_return(nil)
          follow_redirect!
          expect(page.at_css("[data-checkout-stage='authorize']")).to be_present

          allow(Billing::PaymentAuthorization).to receive(:confirm!) do |payment_method:|
            payment_method.update!(status: "active", is_default: true, authorized_at: Time.current)
            Billing::Result.new(status: :active, payment_method: payment_method)
          end
          allow(Billing::Activities::CollectInvoice).to receive(:call)
            .and_return(Billing::Result.new(status: :succeeded, invoice: invoice))

          post authorization_admin_settings_billing_checkout_path(customer.id, invoice)

          expect(response).to redirect_to(checkout_path)
          expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.billing.collection.succeeded"))
          expect(session[:billing_checkout]).to be_nil
        end

        it "answers the Stripe card widget's confirmation with JSON" do
          offer_renewal("stripe", :stripe_setup)
          method = create(:billing_payment_method, customer: customer, provider: "stripe")
          allow(Billing::Activities::SetUpPaymentMethod).to receive(:call).and_return(
            Billing::Result.new(status: :authorization_required, payment_method: method,
                                action: { kind: :stripe_setup, publishable_key: "pk_test", client_secret: "seti_secret" })
          )
          place_order(payment: "stripe")
          expect(response).to redirect_to(checkout_path)

          allow(Billing::PaymentAuthorization).to receive(:confirm!)
            .and_return(Billing::Result.new(status: :invalid, payment_method: method, reason: :authorization_failed))

          post authorization_admin_settings_billing_checkout_path(customer.id, invoice), as: :json

          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.parsed_body["error"]).to be_present
          expect(session[:billing_checkout]).to include("invoice_id" => invoice.id, "payment_method_id" => method.id)

          allow(Billing::PaymentAuthorization).to receive(:confirm!) do |payment_method:|
            payment_method.update!(status: "active", is_default: true, authorized_at: Time.current)
            Billing::Result.new(status: :active, payment_method: payment_method)
          end
          allow(Billing::Activities::CollectInvoice).to receive(:call)
            .and_return(Billing::Result.new(status: :succeeded, invoice: invoice))

          post authorization_admin_settings_billing_checkout_path(customer.id, invoice), as: :json

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body["checkout_url"]).to end_with(checkout_path)
        end

        it "stops before charging when the authorized method cannot become the default" do
          offer_renewal("stripe", :stripe_setup)
          method = create(:billing_payment_method, customer: customer, provider: "stripe")
          allow(Billing::Activities::SetUpPaymentMethod).to receive(:call).and_return(
            Billing::Result.new(status: :authorization_required, payment_method: method,
                                action: { kind: :stripe_setup, publishable_key: "pk_test", client_secret: "seti_secret" })
          )
          place_order(payment: "stripe")
          allow(Billing::PaymentAuthorization).to receive(:confirm!) do |payment_method:|
            payment_method.update!(status: "active", authorized_at: Time.current)
            Billing::Result.new(status: :active, payment_method: payment_method)
          end
          allow(Billing::Activities::MakeDefaultPaymentMethod).to receive(:call)
            .and_return(Billing::Result.new(status: :invalid, reason: :authorization_required))
          expect(Billing::Activities::CollectInvoice).not_to receive(:call)

          post authorization_admin_settings_billing_checkout_path(customer.id, invoice), as: :json

          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.parsed_body["error"]).to be_present
          expect(method.reload.is_default).to be(false)
        end
      end
    end

    describe "PATCH update" do
      def pay_another_way(payment) = patch checkout_path, params: { checkout: { payment: payment, request_key: SecureRandom.uuid } }

      def place_unpaid_order
        allow(Billing::Activities::StartOneTimePayment).to receive(:call) do |invoice:, **|
          Billing::Result.invalid(:provider_unavailable, invoice: invoice)
        end
        place_order
      end

      it "asks for one of the checkout's payment options" do
        place_unpaid_order
        pay_another_way("bogus")

        expect(response).to redirect_to(checkout_path)
        expect(flash[:alert]).to eq(I18n.t("settings_billing.checkout.choose_payment"))
      end

      it "starts the newly chosen one-time payment" do
        place_unpaid_order
        allow(Billing::Activities::StartOneTimePayment).to receive(:call).and_call_original
        stub_charge

        pay_another_way("stripe")

        expect(response).to redirect_to(checkout_path)
        expect(invoice.collection_attempts.sole.payment.provider).to eq("stripe")
      end

      it "reports a saved-card charge blocked by a payment in flight as an alert" do
        Billing::Settings.current.update!(collection_mode: "gateway")
        create(:billing_payment_method, :active, customer: customer, provider: "stripe", is_default: true)
        offer_renewal("stripe", :stripe_setup)
        allow(Billing::Providers).to receive(:readiness_reason).and_return(nil)
        allow(Billing::Activities::CollectInvoice).to receive(:call) do |invoice:, trigger:|
          Billing::Result.new(status: :pending, reason: :in_flight, invoice: invoice)
        end
        place_order(payment: "saved")

        pay_another_way("saved")

        expect(response).to redirect_to(checkout_path)
        expect(flash[:alert]).to eq(I18n.t("admin_settings.flash.billing.collection.pending"))
        expect(flash[:notice]).to be_nil
        expect(Billing::Activities::CollectInvoice).to have_received(:call).with(invoice: invoice, trigger: :recovery).twice
      end
    end

    describe "GET show" do
      it "confirms a paid checkout" do
        stub_charge
        place_order
        invoice.update_columns(status: "paid", paid_at: Time.current)

        get checkout_path

        expect(page.at_css("[data-checkout-stage='done']")).to be_present
        expect(response.body).to include(CGI.escapeHTML(I18n.t("settings_billing.checkout.done.title", plan: "Starter")))
      end

      it "sends a purchase's invoice payment page to the checkout" do
        stub_charge
        place_order

        get admin_settings_billing_invoice_one_time_payment_path(customer.id, invoice)

        expect(response).to redirect_to(checkout_path)
      end

      it "closes a checkout whose enrollment has ended" do
        stub_charge
        place_order
        purchased.update_columns(status: "expired")

        get checkout_path

        expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
        expect(flash[:alert]).to eq(I18n.t("settings_billing.checkout.closed"))
      end
    end

    describe "DELETE destroy" do
      it "abandons an unpaid checkout so another plan can be chosen" do
        allow(Billing::Activities::StartOneTimePayment).to receive(:call) do |invoice:, **|
          Billing::Result.invalid(:provider_unavailable, invoice: invoice)
        end
        place_order
        expect(response).to redirect_to(checkout_path)

        delete checkout_path

        expect(response).to redirect_to(admin_settings_billing_subscription_path(customer.id))
        expect(flash[:notice]).to eq(I18n.t("admin_settings.flash.subscriptions.checkout_cancelled"))
        expect(invoice.reload).to be_void
        expect(purchased.reload.status).to eq("cancelled")
      end

      it "refuses while a payment is still in flight" do
        stub_charge
        place_order

        delete checkout_path

        expect(response).to redirect_to(checkout_path)
        expect(purchased.reload.status).to eq("pending")
      end
    end
  end

  def stub_charge(payload: { "client_secret" => "pi_checkout_secret" })
    allow(Payments::Gateway).to receive(:charge).and_return(prepay_payload: payload, psp_transaction_id: "pi_checkout")
  end

  describe "authorization" do
    let(:other) { create(:customer) }

    it "hides another tenant's checkout behind a 404" do
      sign_in admin
      stub_charge
      place_order
      outsider = create(:user, :admin, customer: other)
      sign_in outsider

      get admin_settings_billing_checkout_path(other.id, invoice)

      expect(response).to have_http_status(:not_found)
    end

    it "denies another tenant's admin on this tenant's URL" do
      sign_in create(:user, :admin, customer: other)
      expect(Billing::Activities::Purchase).not_to receive(:call)

      place_order

      expect(response).to have_http_status(:forbidden).or have_http_status(:found)
    end

    it "denies members" do
      sign_in create(:user, :member, customer: customer)
      expect(Billing::Activities::Purchase).not_to receive(:call)

      get new_path
      expect(response).to have_http_status(:forbidden).or have_http_status(:found)
      place_order
      expect(response).to have_http_status(:forbidden).or have_http_status(:found)
    end
  end
end
