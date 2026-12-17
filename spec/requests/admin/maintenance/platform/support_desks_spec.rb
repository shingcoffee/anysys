# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Maintenance::Platform::SupportDesks", type: :request do
  let(:platform_owner) { find_or_create_platform_owner }
  let(:platform_cid) { ensure_platform_customer.id }
  let(:other_customer) { create(:customer) }
  let(:tenant_admin) { create(:user, :admin, customer: other_customer) }
  let(:secret_token) { "super-secret-zammad-token-xyz" }

  let(:guard_path) { admin_maintenance_platform_support_desk_path(platform_cid) }

  def settings_params(overrides = {})
    {
      support_zammad_settings: {
        base_url: "http://zammad.test",
        callback_base_url: "https://app.example",
        group_name: "Users",
        api_token: ""
      }.merge(overrides)
    }
  end

  it_behaves_like "a platform-owner-guarded GET"

  describe "GET edit — auth guards" do
    let(:guard_path) { edit_admin_maintenance_platform_support_desk_path(platform_cid) }

    it_behaves_like "a platform-owner-guarded GET"
  end

  describe "PATCH update — auth guards" do
    let(:guard_path) { admin_maintenance_platform_support_desk_path(platform_cid) }

    it_behaves_like "a platform-owner-guarded request", :patch
  end

  describe "POST test_connection — auth guards" do
    let(:guard_path) { test_connection_admin_maintenance_platform_support_desk_path(platform_cid) }

    it_behaves_like "a platform-owner-guarded request", :post
  end

  describe "POST install_webhook — auth guards" do
    let(:guard_path) { install_webhook_admin_maintenance_platform_support_desk_path(platform_cid) }

    it_behaves_like "a platform-owner-guarded request", :post
  end

  describe "tenant admin" do
    before { sign_in tenant_admin }

    it "cannot show, edit, or update the platform support desk" do
      configure_zammad!(api_token: secret_token)

      get admin_maintenance_platform_support_desk_path(platform_cid)
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      expect(response).not_to have_http_status(:ok)
      expect(response.body).not_to include(secret_token)

      get edit_admin_maintenance_platform_support_desk_path(platform_cid)
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      expect(response).not_to have_http_status(:ok)

      patch admin_maintenance_platform_support_desk_path(platform_cid),
            params: settings_params(api_token: "hijacked", group_name: "Attackers")
      expect(Support::ZammadSettings.instance.reload.group_name).to eq("Users")
      expect(Support::ZammadSettings.instance.api_token).to eq(secret_token)
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      expect(response).not_to have_http_status(:ok)
    end

    it "cannot test_connection or install_webhook" do
      configure_zammad!(api_token: secret_token)

      post test_connection_admin_maintenance_platform_support_desk_path(platform_cid)
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      expect(response).not_to have_http_status(:ok)

      post install_webhook_admin_maintenance_platform_support_desk_path(platform_cid)
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
      expect(response).not_to have_http_status(:ok)
      expect(Support::ZammadSettings.instance.reload.zammad_webhook_id).to be_nil
    end
  end

  describe "platform owner on a non-platform prefix" do
    before { sign_in platform_owner }

    it "is rejected on the tenant customer prefix" do
      get admin_maintenance_platform_support_desk_path(other_customer.id)
      expect(response).to have_http_status(:not_found)

      get edit_admin_maintenance_platform_support_desk_path(other_customer.id)
      expect(response).to have_http_status(:not_found)

      patch admin_maintenance_platform_support_desk_path(other_customer.id),
            params: settings_params(group_name: "Hijack")
      expect(response).to have_http_status(:not_found)
      expect(Support::ZammadSettings.instance.reload.group_name).not_to eq("Hijack")

      post test_connection_admin_maintenance_platform_support_desk_path(other_customer.id)
      expect(response).to have_http_status(:not_found)

      post install_webhook_admin_maintenance_platform_support_desk_path(other_customer.id)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "platform owner on 81721200" do
    before { sign_in platform_owner }

    it "shows settings without leaking the API token" do
      configure_zammad!(api_token: secret_token)

      get admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("support.ui.settings.title"))
      expect(response.body).to include("http://zammad.test")
      expect(response.body).not_to include(secret_token)
    end

    it "renders the edit form without the existing token value" do
      configure_zammad!(api_token: secret_token)

      get edit_admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("support.ui.settings.api_token_hint"))
      expect(response.body).not_to include(secret_token)
    end

    it "keeps the existing token when api_token is blank" do
      settings = configure_zammad!(api_token: secret_token, group_name: "Users")

      patch admin_maintenance_platform_support_desk_path(platform_cid),
            params: settings_params(api_token: "", group_name: "Users", callback_base_url: "https://app.example/updated")

      expect(response).to redirect_to(admin_maintenance_platform_support_desk_path(platform_cid))
      expect(flash[:notice]).to eq(I18n.t("support.flash.settings_updated"))
      expect(settings.reload.api_token).to eq(secret_token)
      expect(settings.callback_base_url).to eq("https://app.example/updated")

      follow_redirect!
      expect(response.body).not_to include(secret_token)
    end

    it "flashes connection_ok when test_connection succeeds" do
      configure_zammad!(api_token: secret_token)
      stub_zammad(:get, "/api/v1/users/me?expand=true",
                  body: { id: 3, email: "agent@zammad.test", firstname: "Agent" })

      post test_connection_admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to redirect_to(admin_maintenance_platform_support_desk_path(platform_cid))
      expect(flash[:notice]).to eq(I18n.t("support.flash.connection_ok"))
    end

    it "flashes connection_failed when test_connection fails" do
      configure_zammad!(api_token: secret_token)
      stub_zammad(:get, "/api/v1/users/me?expand=true", status: 401, body: { error: "Invalid token" })

      post test_connection_admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to redirect_to(admin_maintenance_platform_support_desk_path(platform_cid))
      expect(flash[:alert]).to include("Invalid token")
      template = I18n.t("support.errors.connection_failed", message: "PLACEHOLDER")
      expect(flash[:alert]).to start_with(template.split("PLACEHOLDER").first)
    end

    it "flashes webhook_installed when install_webhook succeeds" do
      settings = configure_zammad!(
        api_token: secret_token, zammad_webhook_id: nil, zammad_trigger_id: nil, webhook_secret: nil
      )
      stub_zammad(:post, "/api/v1/webhooks?expand=true", status: 201, body: { id: 11, name: "Anysys support" })
      stub_zammad(:post, "/api/v1/triggers?expand=true", status: 201, body: { id: 22, name: "Anysys support index" })

      post install_webhook_admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to redirect_to(admin_maintenance_platform_support_desk_path(platform_cid))
      expect(flash[:notice]).to eq(I18n.t("support.flash.webhook_installed"))
      expect(settings.reload.zammad_webhook_id).to eq(11)
      expect(settings.zammad_trigger_id).to eq(22)
    end

    it "flashes webhook_install_failed when the callback URL is missing" do
      configure_zammad!(api_token: secret_token, callback_base_url: "")

      post install_webhook_admin_maintenance_platform_support_desk_path(platform_cid)

      expect(response).to redirect_to(admin_maintenance_platform_support_desk_path(platform_cid))
      expect(flash[:alert]).to eq(
        I18n.t(
          "support.errors.webhook_install_failed",
          message: I18n.t("support.errors.callback_url_missing")
        )
      )
    end
  end
end
