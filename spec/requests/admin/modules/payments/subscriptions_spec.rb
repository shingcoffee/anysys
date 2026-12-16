# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Modules::Payments::Subscriptions", type: :request do
  let_it_be(:customer) { create(:customer) }
  let!(:payment_module) { enable_module!("payment", customer, name: "Payments") }
  let(:admin) { create(:user, :admin, customer: customer, password: "password123") }
  let!(:member_user) { create(:user, :member, customer: customer) }
  let(:index_path) { "/#{customer.id}/admin/modules/payments/subscriptions" }
  let(:guard_path) { index_path }

  def stub_recurring_gateways
    allow(Payments::RecurringGateways).to receive(:for) do |cust, **|
      next [] unless cust&.id == customer.id

      [Payments::Gateways::Stripe, Payments::Gateways::Paypal, Payments::Gateways::WechatPay]
    end
  end

  def create_member_subscription(**attrs)
    create(:payment_subscription, {
      customer: customer,
      user: member_user,
      provider: "stripe",
      plan_name: "gold",
      amount: 9.99,
      currency: "usd",
      cycle: "monthly",
      status: "active"
    }.merge(attrs))
  end

  it_behaves_like "an admin-guarded GET"

  describe "GET new — auth guards" do
    let(:guard_path) { "#{index_path}/new" }

    it_behaves_like "an admin-guarded GET"
  end

  describe "POST create — auth guards" do
    let(:guard_path) { index_path }

    it_behaves_like "an admin-guarded request", :post
  end

  before do
    Current.customer = customer
    stub_recurring_gateways
    sign_in admin
  end

  it "denies an admin from a DIFFERENT tenant visiting this tenant's subscriptions URL" do
    sign_out admin
    other_admin = create(:user, :admin, customer: create(:customer))
    sign_in other_admin

    get index_path

    expect([302, 403, 404]).to include(response.status)
    expect(response.status).not_to eq(200)
  end

  it "lets the platform owner reach the URL customer's subscriptions" do
    sign_out admin
    sign_in find_or_create_platform_owner

    get index_path
    expect(response).to have_http_status(:ok)
  end

  describe "GET index" do
    it "renders payments-managed subscriptions and the sidebar entry" do
      create_member_subscription(plan_name: "visible-plan")
      create(:payment_subscription, customer: customer, user: member_user, provider: "stripe",
             plan_name: "billing-mandate", managed_by: "billing", next_charge_at: nil)

      get index_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("visible-plan")
      expect(response.body).not_to include("billing-mandate")
      expect(response.body).to include(I18n.t("feature_modules.payment.entries.subscriptions"))
      expect(response.body).to include(index_path)
    end

    it "does not leak another tenant's subscriptions" do
      other = create(:customer)
      create(:payment_subscription, customer: other, user: create(:user, :member, customer: other),
             plan_name: "foreign-plan")

      get index_path
      expect(response.body).not_to include("foreign-plan")
    end
  end

  describe "GET new two-step flow" do
    it "renders the choose step when user_id and provider are missing" do
      get "#{index_path}/new"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(data-subscription-form-step="choose"))
      options = Nokogiri::HTML(response.body).css("select#user_id option").map { |node| node["value"] }
      expect(options).to include(member_user.id.to_s)
      expect(options).not_to include(admin.id.to_s)
    end

    it "renders the choose step when the provider is not a recurring gateway" do
      get "#{index_path}/new", params: { user_id: member_user.id, provider: "alipay" }
      expect(response.body).to include(%(data-subscription-form-step="choose"))
    end

    it "renders the details step for a valid member and token provider" do
      pm = create(:payment_method, user: member_user, customer: customer, provider: "stripe")
      get "#{index_path}/new", params: { user_id: member_user.id, provider: "stripe" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(data-subscription-form-step="details"))
      expect(response.body).to include("subscription[payment_method_id]")
      expect(response.body).to include(pm.display_label)
    end

    it "renders WeChat details without a payment method picker" do
      get "#{index_path}/new", params: { user_id: member_user.id, provider: "wechat_pay" }
      expect(response.body).to include(%(data-subscription-form-step="details"))
      expect(response.body).not_to include("subscription[payment_method_id]")
    end
  end

  describe "POST create" do
    it "creates a token subscription and redirects to show" do
      pm = create(:payment_method, user: member_user, customer: customer, provider: "stripe")
      subscription = create_member_subscription(payment_method: pm)
      allow(Payments::Activities::CreateSubscription).to receive(:call).and_return(
        Payments::Activities::CreateSubscription::Result.new(
          status: :created, subscription: subscription, errors: nil
        )
      )

      post index_path, params: {
        subscription: {
          user_id: member_user.id, provider: "stripe", plan_name: "gold",
          amount: "9.99", currency: "usd", cycle: "monthly", payment_method_id: pm.id
        }
      }
      expect(response).to redirect_to("#{index_path}/#{subscription.id}")
      expect(flash[:notice]).to eq(I18n.t("comp_payments.flash.subscription_created"))
      expect(Payments::Activities::CreateSubscription).to have_received(:call).with(
        hash_including(customer: customer, user: member_user, provider: "stripe", payment_method: pm)
      )
    end

    it "creates a WeChat Pay subscription without a payment method" do
      subscription = create_member_subscription(provider: "wechat_pay", currency: "cny",
                                                status: "pending_sign", payment_method: nil)
      allow(Payments::Activities::CreateSubscription).to receive(:call).and_return(
        Payments::Activities::CreateSubscription::Result.new(
          status: :created, subscription: subscription, errors: nil
        )
      )

      post index_path, params: {
        subscription: {
          user_id: member_user.id, provider: "wechat_pay", plan_name: "wechat-gold",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      expect(response).to redirect_to("#{index_path}/#{subscription.id}")
      expect(Payments::Activities::CreateSubscription).to have_received(:call).with(
        hash_including(provider: "wechat_pay", payment_method: nil, user: member_user)
      )
    end

    it "re-renders details with errors when create is invalid" do
      errors = { plan_name: ["must be present"] }
      allow(Payments::Activities::CreateSubscription).to receive(:call).and_return(
        Payments::Activities::CreateSubscription::Result.new(
          status: :invalid, subscription: nil, errors: errors
        )
      )

      post index_path, params: {
        subscription: {
          user_id: member_user.id, provider: "wechat_pay", plan_name: "",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(%(data-subscription-form-step="details"))
      expect(Nokogiri::HTML(response.body).text).to include("must be present")
    end

    it "re-renders with an alert when the provider is not configured" do
      allow(Payments::Activities::CreateSubscription).to receive(:call)
        .and_raise(Payments::Errors::CredentialsMissing, "none")

      post index_path, params: {
        subscription: {
          user_id: member_user.id, provider: "wechat_pay", plan_name: "gold",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(I18n.t("comp_payments.flash.subscription_create_unavailable"))
    end

    it "returns 404 when the member belongs to another tenant" do
      foreign = create(:user, :member, customer: create(:customer))
      allow(Payments::Activities::CreateSubscription).to receive(:call)

      post index_path, params: {
        subscription: {
          user_id: foreign.id, provider: "wechat_pay", plan_name: "gold",
          amount: "20.00", currency: "cny", cycle: "monthly"
        }
      }
      expect(response).to have_http_status(:not_found)
      expect(Payments::Activities::CreateSubscription).not_to have_received(:call)
    end

    it "returns 404 when the payment method belongs to another member" do
      other_member = create(:user, :member, customer: customer)
      their_pm = create(:payment_method, user: other_member, customer: customer, provider: "stripe")
      allow(Payments::Activities::CreateSubscription).to receive(:call)

      post index_path, params: {
        subscription: {
          user_id: member_user.id, provider: "stripe", plan_name: "gold",
          amount: "9.99", currency: "usd", cycle: "monthly", payment_method_id: their_pm.id
        }
      }
      expect(response).to have_http_status(:not_found)
      expect(Payments::Activities::CreateSubscription).not_to have_received(:call)
    end
  end

  describe "GET show" do
    it "renders the subscription and its period payments" do
      sub = create_member_subscription(plan_name: "show-plan")
      order = create(:payment_order, customer: customer, currency: "USD", subject: "show-plan",
                     amount: 9.99, external_ref: "sub-#{sub.id}-#{Date.today}")
      create(:payment, customer: customer, payment_order: order, provider: "stripe", flow: "card",
             out_trade_no: "ot-show", amount: 9.99, status: "succeeded")

      get "#{index_path}/#{sub.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("show-plan")
      expect(response.body).to include("ot-show")
    end

    it "returns 404 for a billing mandate" do
      sub = create_member_subscription(plan_name: "mandate", managed_by: "billing", next_charge_at: nil)
      get "#{index_path}/#{sub.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for another tenant's subscription" do
      other = create(:customer)
      sub = create(:payment_subscription, customer: other, user: create(:user, :member, customer: other),
                   plan_name: "foreign")
      get "#{index_path}/#{sub.id}"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST cancellation" do
    it "cancels a payments-managed subscription" do
      sub = create_member_subscription
      allow(Payments::Activities::CancelSubscription).to receive(:call).and_return(sub)

      post "#{index_path}/#{sub.id}/cancellation"
      expect(response).to redirect_to("#{index_path}/#{sub.id}")
      expect(flash[:notice]).to eq(I18n.t("comp_payments.flash.subscription_cancelled"))
      expect(Payments::Activities::CancelSubscription).to have_received(:call).with(
        customer: customer, subscription: sub
      )
    end

    it "redirects with the existing unavailable flash when credentials are missing" do
      sub = create_member_subscription
      allow(Payments::Activities::CancelSubscription).to receive(:call)
        .and_raise(Payments::Errors::CredentialsMissing, "none")

      post "#{index_path}/#{sub.id}/cancellation"
      expect(response).to redirect_to("#{index_path}/#{sub.id}")
      expect(flash[:alert]).to eq(I18n.t("comp_payments.flash.subscription_cancel_unavailable"))
    end
  end

  it "exposes Subscriptions in the Payments module navigation" do
    entries = FeatureModules::Payment::Registration.sidebar_contributions(nil).fetch(:entries)
    expect(entries.map(&:entry_key)).to include("subscriptions")
    expect(entries.find { |entry| entry.entry_key == "subscriptions" }.path.call(customer.id))
      .to eq("/#{customer.id}/admin/modules/payments/subscriptions")
  end
end
