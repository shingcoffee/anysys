# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::ZammadSettingsComponent, type: :component do
  let(:secret) { "zammad-secret-token-value" }
  let(:settings) do
    double(
      "Support::ZammadSettings",
      configured?: true,
      base_url: "http://127.0.0.1:3001",
      callback_base_url: "https://app.example",
      group_name: "Users",
      api_token_present?: true,
      webhook_installed?: true,
      webhook_url: "https://app.example/support/webhooks/zammad",
      api_token: secret
    )
  end

  def stub_desk_routes
    without_partial_double_verification do
      allow(vc_test_controller).to receive(:test_connection_admin_maintenance_platform_support_desk_path)
        .and_return("/81721200/admin/maintenance/platform/support_desk/test_connection")
      allow(vc_test_controller).to receive(:install_webhook_admin_maintenance_platform_support_desk_path)
        .and_return("/81721200/admin/maintenance/platform/support_desk/install_webhook")
      allow(vc_test_controller).to receive(:edit_admin_maintenance_platform_support_desk_path)
        .and_return("/81721200/admin/maintenance/platform/support_desk/edit")
    end
    vc_test_controller.params[:customer_id] = "81721200"
  end

  before { stub_desk_routes }

  it "renders connection status, webhook details, and actions without the token value" do
    render_inline(described_class.new(settings: settings))

    expect(page).to have_text(I18n.t("common.status.configured"))
    expect(page).to have_text("http://127.0.0.1:3001")
    expect(page).to have_text(I18n.t("support.ui.settings.token_present"))
    expect(page).to have_text(I18n.t("support.ui.settings.webhook_installed_yes"))
    expect(page).to have_text("https://app.example/support/webhooks/zammad")
    expect(page).to have_button(I18n.t("support.ui.settings.test_connection"))
    expect(page).to have_button(I18n.t("support.ui.settings.install_webhook"))
    expect(page).to have_link(I18n.t("common.actions.edit"), href: "/81721200/admin/maintenance/platform/support_desk/edit")
    expect(page).to have_css("form[action='/81721200/admin/maintenance/platform/support_desk/test_connection'][method='post']")
    expect(page).to have_css("form[action='/81721200/admin/maintenance/platform/support_desk/install_webhook'][method='post']")
    expect(page).not_to have_text(secret)
    expect(page).not_to have_css("input[value='#{secret}']")
  end

  it "renders the unconfigured empty-ish status" do
    unconfigured = double(
      "Support::ZammadSettings",
      configured?: false,
      base_url: nil,
      api_token_present?: false,
      webhook_installed?: false,
      webhook_url: nil,
      api_token: secret
    )
    render_inline(described_class.new(settings: unconfigured))

    expect(page).to have_text(I18n.t("support.ui.settings.not_configured"))
    expect(page).to have_text(I18n.t("support.ui.settings.token_absent"))
    expect(page).to have_text(I18n.t("support.ui.settings.webhook_installed_no"))
    expect(page).to have_text(I18n.t("common.labels.em_dash"))
    expect(page).not_to have_text(secret)
  end
end
