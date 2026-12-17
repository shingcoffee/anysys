# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Admin::SettingsGeneralComponent, type: :component do
  let(:website) { build_stubbed(:website, name: "Acme", tagline: "Hello", published: false, seo: { "title" => "Acme" }) }

  def render_settings(**opts)
    render_inline(
      Websites::Admin::SettingsFormComponent.new(
        website: website,
        customer_id: "81721200",
        form_url: "/81721200/admin/settings/modules/website/site",
        **opts
      )
    )
  end

  it "renders publish, identity, and SEO rows inside the general panel" do
    render_settings(layouts: [OpenStruct.new(key: "inner_a", display_name: "Simple page")])

    expect(page).to have_css("#website-settings-panel-general #website-settings-publish")
    expect(page).to have_css("#website_published[role='switch']")
    expect(page).to have_css("#website_published_hint", text: I18n.t("website_settings.publishing.hint"))
    expect(page).to have_field("website[name]", with: "Acme")
    expect(page).to have_field("website[seo][title]", with: "Acme")
    expect(page).to have_css("#website-settings-layout")
  end

  it "omits page defaults when no layouts are supplied" do
    render_settings(layouts: [])

    expect(page).not_to have_css("#website-settings-layout")
  end
end
