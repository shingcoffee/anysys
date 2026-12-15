# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Banners", type: :request do
  let(:tenant)        { create(:customer) }
  let(:customer)      { tenant }
  let(:tenant_admin)  { create(:user, :admin, customer: tenant) }
  let(:admin)         { tenant_admin }
  let(:tenant_member) { create(:user, :member, customer: tenant) }
  let(:guard_path)    { admin_banners_path(tenant.id) }

  it_behaves_like "an admin-guarded request", :get

  def refresh(customer: tenant, referer: admin_dashboard_path(customer.id))
    headers = { "Turbo-Frame" => Banners::StackComponent::DOM_ID }
    headers["HTTP_REFERER"] = referer if referer
    get admin_banners_path(customer.id), headers: headers
  end

  def banner_frame
    Nokogiri::HTML(response.body).at_css("turbo-frame##{Banners::StackComponent::DOM_ID}")
  end

  def source_present?(source)
    banner_frame.at_css(%([data-banner-source="#{source}"])).present?
  end

  describe "tenant admin" do
    before { sign_in tenant_admin }

    it "renders the stack frame with live announcements and without the app layout" do
      create(:platform_announcement, :published, :all_customers, body_en: "QA-FRAME-NOTICE")

      refresh

      expect(response).to have_http_status(:ok)
      expect(banner_frame.text).to include("QA-FRAME-NOTICE")
      expect(response.body).not_to include("main-content")
    end

    it "leaves out announcements the viewer already dismissed" do
      announcement = create(:platform_announcement, :published, :all_customers, body_en: "QA-DISMISSED-NOTICE")
      BannerDismissal.record!(customer_id: tenant.id, user_id: tenant_admin.id,
                              key: "platform_announcements-#{announcement.id}", expires_at: nil)

      refresh

      expect(banner_frame.text).not_to include("QA-DISMISSED-NOTICE")
    end

    it "uses the referring page to hide the billing prompt on billing settings" do
      create(:billing_plan)

      refresh(referer: "http://www.example.com#{admin_dashboard_path(tenant.id)}")
      expect(source_present?("billing_purchase_prompt")).to be(true)

      refresh(referer: "http://www.example.com#{admin_settings_billing_subscription_path(tenant.id)}")
      expect(source_present?("billing_purchase_prompt")).to be(false)
    end

    it "ignores a referer from another host" do
      create(:billing_plan)

      refresh(referer: "https://evil.example#{admin_settings_billing_subscription_path(tenant.id)}")

      expect(response).to have_http_status(:ok)
      expect(source_present?("billing_purchase_prompt")).to be(true)
    end

    it "renders without a referer" do
      refresh(referer: nil)

      expect(response).to have_http_status(:ok)
      expect(banner_frame).to be_present
    end
  end

  describe "member" do
    before { sign_in tenant_member }

    it "is denied" do
      refresh

      expect(response).not_to have_http_status(:ok)
    end
  end

  describe "cross-tenant" do
    it "forbids an admin of another tenant" do
      sign_in create(:user, :admin, customer: create(:customer))

      refresh

      expect(response).to have_http_status(:forbidden).or have_http_status(:redirect)
    end
  end

  describe "owner acting-as" do
    let(:platform_owner) { find_or_create_platform_owner }
    let(:platform_cid)   { ensure_platform_customer.id }

    it "keeps the acting-as banner, which a server-side broadcast could not know about" do
      sign_in platform_owner
      patch admin_maintenance_platform_customer_context_path(platform_cid), params: { customer_id: tenant.id }

      refresh

      expect(response).to have_http_status(:ok)
      expect(source_present?("platform_context")).to be(true)
    end
  end
end
