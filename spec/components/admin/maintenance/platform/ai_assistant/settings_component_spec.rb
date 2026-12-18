# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Platform::AiAssistant::SettingsComponent, type: :component do
  let(:providers) { %w[openai_whisper cursor].map { AiAssistant::Providers.for(_1) } }
  let(:rows) do
    {
      "cursor" => build(:ai_assistant_provider_settings, provider: "cursor", api_key: "cur", config: "{}",
                                                          transcribe_active: false, generation_active: true)
    }
  end

  def render_settings(selected_key: "cursor", **options)
    render_inline(described_class.new(customer_id: 81721200, providers: providers, rows: rows,
                                      selected_key: selected_key, **options))
  end

  it "puts the job assignments above the provider list and the selected provider's panel" do
    render_settings

    html = page.native.to_html
    expect(html.index("data-job-assignments")).to be < html.index("data-provider-list")
    expect(html.index("data-provider-list")).to be < html.index("data-provider-panel")
    expect(page).to have_css("h2", text: I18n.t("ai_assistant.platform_settings.nav_label"))
    expect(page).to have_text(I18n.t("ai_assistant.platform_settings.providers_section_hint"))
    expect(page).to have_css("[data-provider-panel='cursor']")
  end

  it "points both forms and Test connection at the selected provider" do
    render_settings

    base = "/81721200/admin/maintenance/platform/module_settings/ai_assistant/settings"
    expect(page).to have_css("form[data-job-assignments][action='#{base}?provider=cursor']")
    expect(page).to have_css("form[data-provider-form][action='#{base}?provider=cursor']")
    expect(page).to have_css("form[action='#{base}/test_connection?provider=cursor']")
    expect(page).to have_css("a[href='#{base}?provider=openai_whisper']", minimum: 1)
  end

  it "falls back to the first provider for an unknown selection" do
    render_settings(selected_key: "missing")

    expect(page).to have_css("[data-provider-panel='openai_whisper']")
  end

  it "shows a failed jobs save's errors on the jobs form only" do
    render_settings(errors: [ "This provider is not configured." ], failed_section: :jobs,
                    submitted_assignees: { generation_assignee: "" })

    expect(page.find("form[data-job-assignments]")).to have_text("This provider is not configured.")
    expect(page.find("form[data-provider-form]")).not_to have_text("This provider is not configured.")
    expect(page).to have_css("select[name='ai_assistant_provider_settings[generation_assignee]'] option[value=''][selected]")
  end

  it "shows a failed vendor save's errors and submitted values on the panel only" do
    submitted = build(:ai_assistant_provider_settings, provider: "cursor", api_key: "cur", config: "{}",
                                                       transcribe_active: false, generation_active: true)
    submitted.write_config(chat_model: "submitted-model")

    render_settings(errors: [ "Chat model is invalid." ], failed_section: :vendor, panel_settings: submitted)

    expect(page.find("form[data-provider-form]")).to have_text("Chat model is invalid.")
    expect(page.find("form[data-job-assignments]")).not_to have_text("Chat model is invalid.")
    expect(page.find("input[name='ai_assistant_provider_settings[chat_model]']")[:value]).to eq("submitted-model")
  end
end
