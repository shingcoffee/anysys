# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Platform::AiAssistant::JobAssignmentsComponent, type: :component do
  let(:keys) { %w[openai_whisper aws_transcribe cursor deepseek] }
  let(:rows) do
    {
      "openai_whisper" => build(:ai_assistant_provider_settings, provider: "openai_whisper", api_key: "sk",
                                                                  config: "{}", transcribe_active: true,
                                                                  generation_active: false),
      "cursor" => build(:ai_assistant_provider_settings, provider: "cursor", api_key: "cur", config: "{}",
                                                          transcribe_active: false, generation_active: true)
    }
  end
  let(:entries) do
    Admin::Maintenance::Platform::AiAssistant::ProviderEntry.build_all(keys.map { AiAssistant::Providers.for(_1) }, rows)
  end

  def render_jobs(errors: [], submitted: {})
    render_inline(described_class.new(entries: entries, form_path: "/81721200/settings?provider=cursor",
                                      errors: errors, submitted: submitted))
  end

  def select_for(job) = page.find("select[name='ai_assistant_provider_settings[#{job}_assignee]']")

  it "posts the jobs section as a PATCH to the selected provider" do
    render_jobs

    expect(page).to have_css("form[action='/81721200/settings?provider=cursor'][data-job-assignments]")
    expect(page).to have_css("input[name='_method'][value='patch']", visible: :all)
    expect(page).to have_css("input[name='section'][value='jobs']", visible: :all)
    expect(page).to have_button(I18n.t("ai_assistant.platform_settings.save"))
  end

  it "labels each select with the job title and hint" do
    render_jobs

    %i[transcribe generation].each do |job|
      expect(page).to have_css("label[for='ai_assistant_provider_settings_#{job}_assignee']",
                               text: I18n.t("ai_assistant.platform_settings.jobs.#{job}"))
      expect(select_for(job)[:"aria-describedby"]).to eq("ai_assistant_provider_settings_#{job}_assignee_hint")
      expect(page).to have_text(I18n.t("ai_assistant.platform_settings.jobs.#{job}_hint"))
    end
  end

  it "offers only providers that support the job" do
    render_jobs

    expect(select_for(:transcribe)).to have_css("option[value='aws_transcribe']")
    expect(select_for(:transcribe)).not_to have_css("option[value='cursor']")
    expect(select_for(:generation)).to have_css("option[value='deepseek']")
    expect(select_for(:generation)).not_to have_css("option[value='aws_transcribe']")
  end

  it "selects the current holder of each job" do
    render_jobs

    expect(select_for(:transcribe)).to have_css("option[value='openai_whisper'][selected]")
    expect(select_for(:generation)).to have_css("option[value='cursor'][selected]")
  end

  it "disables providers that are not set up and says so" do
    render_jobs

    option = select_for(:generation).find("option[value='deepseek']")
    expect(option[:disabled]).to eq("disabled")
    expect(option.text).to eq(I18n.t("ai_assistant.platform_settings.jobs.option_not_set_up", name: "DeepSeek"))
    expect(select_for(:generation).find("option[value='cursor']")[:disabled]).to be_nil
  end

  it "re-selects the submitted choice after a failed save, never disabling it" do
    render_jobs(submitted: { generation_assignee: "deepseek", transcribe_assignee: "" })

    option = select_for(:generation).find("option[value='deepseek']")
    expect(option[:selected]).to eq("selected")
    expect(option[:disabled]).to be_nil
    expect(option.text).to eq("DeepSeek")
    expect(select_for(:transcribe)).to have_css("option[value=''][selected]",
                                                text: I18n.t("ai_assistant.platform_settings.jobs.not_assigned"))
  end

  it "summarizes the model the holder uses, when the vendor has one" do
    render_jobs

    transcribe = page.find("[data-job='transcribe'] [data-job-model]")
    expect(transcribe).to have_text(I18n.t("ai_assistant.platform_settings.jobs.model_summary",
                                           label: "Model", value: "whisper-1"))
    expect(page.find("[data-job='generation'] [data-job-model]")).to have_text(
      I18n.t("ai_assistant.platform_settings.jobs.provider_default")
    )
  end

  it "shows no model summary for an unassigned job" do
    rows.delete("cursor")
    render_jobs

    expect(page).not_to have_css("[data-job='generation'] [data-job-model]")
    expect(select_for(:generation)).to have_css("option[value=''][selected]")
  end

  it "shows a failed save's errors" do
    render_jobs(errors: [ "This provider is not configured." ])

    expect(page).to have_text("This provider is not configured.")
  end
end
