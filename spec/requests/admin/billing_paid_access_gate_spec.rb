# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Billing paid-access gate", type: :request do
  include_context "admin records"

  let(:billing_path) { admin_settings_billing_subscription_path(customer.id) }

  before { create(:billing_plan, :default_plan, trial_days: 7) }

  def expire_trial!
    customer
    travel 8.days
  end

  context "when the tenant's free access has ended" do
    before do
      expire_trial!
      sign_in admin
    end

    it "sends every admin URL to the subscription page" do
      [admin_root_path(customer.id), admin_setting_path(customer.id), admin_domains_path(customer.id)].each do |path|
        get path
        expect(response).to redirect_to(billing_path)
      end
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(CGI.escapeHTML(I18n.t("admin_settings.flash.billing.free_trial_ended")))
    end

    it "answers non-HTML requests with 402" do
      get admin_setting_path(customer.id), as: :json
      expect(response).to have_http_status(:payment_required)
      expect(response.parsed_body).to include("error" => "payment_required", "location" => billing_path)
    end

    it "keeps the purchase flow and Help & Support reachable" do
      [billing_path, admin_settings_billing_path(customer.id), admin_settings_billing_payment_methods_path(customer.id),
       admin_help_docs_path(customer.id)].each do |path|
        get path
        expect(response).to have_http_status(:ok), "expected #{path} to stay open"
      end
    end

    it "lets the admin sign out" do
      delete destroy_user_session_path
      expect(response).not_to redirect_to(billing_path)
    end

    it "lifts once a paid subscription is active" do
      paid = create(:billing_plan, code: "paid")
      Billing::Subscription.unscoped_by_tenant.find_by!(customer_id: customer.id).update!(billing_plan_id: paid.id,
        status: "active", amount_cents: 2_900, trial_end: nil, current_period_start: 1.day.ago,
        current_period_end: 29.days.from_now, plan_snapshot: Billing::PlanChangePolicy.snapshot(plan: paid, currency: "USD"))
      get admin_setting_path(customer.id)
      expect(response).to have_http_status(:ok)
    end
  end

  it "leaves admins alone during the free trial" do
    sign_in admin
    get admin_setting_path(customer.id)
    expect(response).to have_http_status(:ok)
  end

  it "never holds back the platform owner inside an expired tenant" do
    expire_trial!
    sign_in find_or_create_platform_owner
    get admin_setting_path(customer.id)
    expect(response).to have_http_status(:ok)
  end

  it "does not affect members of an expired tenant" do
    expire_trial!
    sign_in create(:user, :member, customer: customer)
    get member_dashboard_path(customer.id)
    expect(response).not_to redirect_to(billing_path)
  end
end
