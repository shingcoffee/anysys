# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::ZammadSettingsFormComponent, type: :component do
  let(:secret) { "zammad-secret-token-value" }
  let(:settings) do
    double(
      "Support::ZammadSettings",
      base_url: "http://127.0.0.1:3001",
      callback_base_url: "https://app.example",
      group_name: "Users",
      api_token: secret,
      api_token_present?: true
    )
  end
  let(:url) { "/81721200/admin/maintenance/platform/support_desk" }

  before do
    without_partial_double_verification do
      allow(vc_test_controller).to receive(:admin_maintenance_platform_support_desk_path)
        .and_return(url)
    end
    vc_test_controller.params[:customer_id] = "81721200"
  end

  def render_form(errors: {})
    render_inline(described_class.new(settings: settings, errors: errors, url: url))
  end

  it "posts a PATCH under support_zammad_settings and never renders the token" do
    render_form

    expect(page).to have_css("form[action='#{url}']")
    expect(page).to have_field("support_zammad_settings[base_url]", with: "http://127.0.0.1:3001")
    expect(page).to have_field("support_zammad_settings[callback_base_url]", with: "https://app.example")
    expect(page).to have_field("support_zammad_settings[group_name]", with: "Users")
    expect(page).to have_field("support_zammad_settings[api_token]", type: "password")
    expect(page).to have_css("input[name='support_zammad_settings[api_token]'][value='']", visible: :all)
    expect(page).to have_text(I18n.t("support.ui.settings.api_token_hint"))
    expect(page).to have_button(I18n.t("common.actions.save"))
    expect(page).to have_link(I18n.t("common.actions.cancel"), href: url)
    expect(page).not_to have_text(secret)
    expect(page).not_to have_css("input[value='#{secret}']")
  end

  it "renders field and base errors" do
    render_form(errors: { base: ["unreachable"], base_url: ["can't be blank"] })

    expect(page).to have_text("unreachable")
    expect(page).to have_text("can't be blank")
    expect(page).to have_css("[aria-invalid='true']#support_zammad_settings_base_url")
  end
end
