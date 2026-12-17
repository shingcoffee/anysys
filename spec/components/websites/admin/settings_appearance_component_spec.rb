# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Admin::SettingsAppearanceComponent, type: :component do
  let(:website) { build_stubbed(:website, theme: Website::DEFAULT_THEME.dup) }

  def render_settings(record = website)
    render_inline(
      Websites::Admin::SettingsFormComponent.new(
        website: record,
        customer_id: "81721200",
        form_url: "/81721200/admin/settings/modules/website/site"
      )
    )
  end

  it "renders compact presets, a closed fine-tune panel, and the live preview" do
    render_settings

    expect(page).to have_css("#website-settings-panel-appearance [data-theme-presets]", visible: :all)
    expect(page).to have_css("input[name='website[theme][preset]']", visible: :all, count: Websites::ThemePresets.keys.size)
    expect(page).to have_css("details[data-theme-customize]:not([open])", visible: :all)
    expect(page).to have_css("[data-theme-preview-swatch]", visible: :all)
    expect(page).to have_css("h2", text: I18n.t("website.admin.settings.theme.presets"), visible: :all)
  end

  it "opens fine-tune when the stored theme is customized" do
    stored = Websites::ThemePresets.theme("midnight").to_stored.merge("accent" => "rose")
    render_settings(build_stubbed(:website, theme: stored))

    expect(page).to have_css("details[data-theme-customize][open]", visible: :all)
  end
end
