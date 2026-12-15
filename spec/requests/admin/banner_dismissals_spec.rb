# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::BannerDismissals", type: :request do
  let(:tenant)        { create(:customer) }
  let(:customer)      { tenant }
  let(:tenant_admin)  { create(:user, :admin, customer: tenant) }
  let(:admin)         { tenant_admin }
  let(:tenant_member) { create(:user, :member, customer: tenant) }
  let(:guard_path)    { admin_banner_dismissals_path(tenant.id) }

  it_behaves_like "an admin-guarded request", :post

  def announcement_key(announcement)
    "platform_announcements-#{announcement.id}"
  end

  def dismiss(key, customer: tenant, path: nil)
    params = { key: key }
    params[:path] = path unless path.nil?
    post admin_banner_dismissals_path(customer.id),
         params: params,
         headers: { "HTTP_REFERER" => admin_dashboard_path(customer.id) }
  end

  def banner_stack(html = response.body)
    Nokogiri::HTML(html).at_css("#app-banners")
  end

  describe "tenant admin" do
    before { sign_in tenant_admin }

    it "persists a targeted live dismissal for the user and redirects" do
      announcement = create(:platform_announcement, :published, :all_customers)
      dismiss(announcement_key(announcement))

      row = BannerDismissal.find_by!(
        user_id: tenant_admin.id, customer_id: tenant.id, banner_key: announcement_key(announcement)
      )
      expect(row.expires_at).to be_nil
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))
    end

    it "is idempotent when the same announcement is dismissed twice" do
      announcement = create(:platform_announcement, :published, :all_customers)
      dismiss(announcement_key(announcement))
      dismiss(announcement_key(announcement))

      expect(BannerDismissal.count).to eq(1)
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))
    end

    it "survives a new session, unlike the previous session-only dismissal" do
      announcement = create(:platform_announcement, :published, :all_customers, body_en: "QA-PERSISTED-NOTICE")
      dismiss(announcement_key(announcement))

      sign_out tenant_admin
      sign_in tenant_admin
      get admin_dashboard_path(tenant.id)

      expect(response).to have_http_status(:ok)
      expect(banner_stack&.text).not_to include("QA-PERSISTED-NOTICE")
    end

    it "does not leak one admin's dismissal to another admin of the same tenant" do
      announcement = create(:platform_announcement, :published, :all_customers, body_en: "QA-OTHER-ADMIN-NOTICE")
      dismiss(announcement_key(announcement))

      other_admin = create(:user, :admin, customer: tenant)
      sign_out tenant_admin
      sign_in other_admin
      get admin_dashboard_path(tenant.id)

      expect(response.body).to include("QA-OTHER-ADMIN-NOTICE")
    end

    it "responds with a Turbo Stream replacing the banner stack" do
      announcement = create(:platform_announcement, :published, :all_customers)
      post admin_banner_dismissals_path(tenant.id),
           params: { key: announcement_key(announcement) },
           headers: { "HTTP_REFERER" => admin_dashboard_path(tenant.id),
                      "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(target="#{Banners::StackComponent::DOM_ID}"))
      expect(response.body).to include("turbo-stream")
    end

    it "does not store draft, untargeted, unknown, or non-dismissible keys and still redirects" do
      draft = create(:platform_announcement, :draft, :all_customers)
      other = create(:customer)
      untargeted = create(
        :platform_announcement, :published, :selected,
        target_rules: {
          "type" => "group",
          "joins" => [],
          "conditions" => [
            { "field" => "id", "operator" => "equals", "value" => other.id.to_s }
          ]
        }
      )
      subscription = create(:billing_subscription, customer: tenant)
      create(:billing_invoice, :open, customer: tenant, subscription: subscription,
             total_cents: 2900, due_at: 1.week.from_now)

      dismiss(announcement_key(draft))
      expect(BannerDismissal.find_by(banner_key: announcement_key(draft))).to be_nil
      expect(response).to have_http_status(:redirect)

      dismiss(announcement_key(untargeted))
      expect(BannerDismissal.find_by(banner_key: announcement_key(untargeted))).to be_nil
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))

      dismiss("unknown-banner-key")
      expect(BannerDismissal.find_by(banner_key: "unknown-banner-key")).to be_nil
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))

      dismiss("billing_purchase_prompt-unpaid_invoice")
      expect(BannerDismissal.find_by(banner_key: "billing_purchase_prompt-unpaid_invoice")).to be_nil
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))
      expect(BannerDismissal.count).to eq(0)
    end

    it "stores a 7-day free-plan dismissal and hides the banner on the next dashboard load" do
      create(:billing_plan)
      dismiss("billing_purchase_prompt-free_plan")

      row = BannerDismissal.find_by!(
        user_id: tenant_admin.id, customer_id: tenant.id, banner_key: "billing_purchase_prompt-free_plan"
      )
      expect(row.expires_at).to be_within(1.minute).of(7.days.from_now)
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))

      get admin_dashboard_path(tenant.id)
      expect(response).to have_http_status(:ok)
      expect(banner_stack.at_css('[data-banner-source="billing_purchase_prompt"]')).to be_nil
    end

    it "ignores a forged path without error" do
      announcement = create(:platform_announcement, :published, :all_customers)
      key = announcement_key(announcement)

      dismiss(key, path: "//evil.example")
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))
      expect(BannerDismissal.find_by!(banner_key: key).expires_at).to be_nil

      dismiss(key, path: "https://x")
      expect(response).to redirect_to(admin_dashboard_path(tenant.id))
      expect(BannerDismissal.count).to eq(1)
    end
  end

  describe "member" do
    before { sign_in tenant_member }

    it "is denied without storing a dismissal" do
      announcement = create(:platform_announcement, :published, :all_customers)
      dismiss(announcement_key(announcement))
      expect(BannerDismissal.count).to eq(0)
    end
  end

  describe "cross-tenant dismiss" do
    let(:other)       { create(:customer) }
    let(:other_admin) { create(:user, :admin, customer: other) }

    it "forbids admin of A from dismissing on B's URL and does not leak session state" do
      announcement = create(:platform_announcement, :published, :all_customers)

      sign_in tenant_admin
      dismiss(announcement_key(announcement), customer: other)

      expect(response).to have_http_status(:forbidden).or have_http_status(:redirect)
      expect(response).not_to have_http_status(:ok)
      expect(BannerDismissal.count).to eq(0)

      sign_out tenant_admin
      sign_in other_admin
      get admin_dashboard_path(other.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(announcement.body_en)
    end
  end

  describe "owner acting-as" do
    let(:platform_owner) { find_or_create_platform_owner }
    let(:platform_cid)   { ensure_platform_customer.id }

    it "stores the dismissal against the acted-as tenant, not 81721200" do
      announcement = create(:platform_announcement, :published, :all_customers, body_en: "QA-OWNER-ACT-AS-DISMISS")
      sign_in platform_owner
      patch admin_maintenance_platform_customer_context_path(platform_cid),
            params: { customer_id: tenant.id }
      dismiss(announcement_key(announcement), customer: tenant)

      row = BannerDismissal.find_by(
        user_id: platform_owner.id, customer_id: tenant.id, banner_key: announcement_key(announcement)
      )
      expect(row).to be_present
      expect(row.expires_at).to be_nil
      expect(BannerDismissal.where(user_id: platform_owner.id, customer_id: platform_cid)).to be_empty

      other = create(:customer)
      get admin_dashboard_path(other.id)
      expect(banner_stack&.text).to include("QA-OWNER-ACT-AS-DISMISS")
    end
  end
end
