# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Activities::UpdateProviderSettings do
  let!(:settings) do
    create(:ai_assistant_provider_settings, api_key: "OLD_SECRET",
           transcribe_active: false, generation_active: false)
  end

  def update(provider: "openai_whisper", **params)
    described_class.call(provider: provider, params: params)
  end

  it "fails validation when api_key is blank on a new unconfigured row" do
    AiAssistant::ProviderSettings.delete_all
    res = described_class.call(provider: "openai_whisper", params: { api_key: "" })
    expect(res.success?).to eq(false)
    expect(res.errors.join(" ")).to match(/api key/i)
  end

  it "updates non-secret fields and rotates the api_key on non-blank submission" do
    res = update(api_key: "NEW_SECRET", model: "whisper-1", organization: "org-2")
    expect(res.success?).to eq(true)
    expect(settings.reload).to have_attributes(api_key: "NEW_SECRET")
    expect(settings.config_value(:organization)).to eq("org-2")
  end

  it "preserves the existing api_key when submitted blank" do
    update(api_key: "", model: "whisper-1")
    expect(settings.reload.api_key).to eq("OLD_SECRET")
  end

  it "deletes a config key back to its provider default when submitted blank" do
    settings.write_config(organization: "org-custom")
    settings.save!
    update(api_key: "k", organization: "")
    expect(settings.reload.config_value(:organization)).to be_nil
  end

  it "deletes a blank chat_model so the vendor default applies" do
    settings.write_config(chat_model: "gpt-4o")
    settings.save!
    update(api_key: "k", chat_model: "")
    expect(settings.reload.config_value(:chat_model)).to be_nil
  end

  it "leaves job assignments unchanged on a credentials save" do
    settings.update!(transcribe_active: true, generation_active: false)
    update(api_key: "K")
    expect(settings.reload).to have_attributes(transcribe_active: true, generation_active: false)
  end

  it "refreshes the model list after saving any generation vendor" do
    deepseek = AiAssistant::ProviderSettings.for_provider("deepseek")
    expect {
      update(provider: "deepseek", api_key: "K")
    }.to have_enqueued_job(AiAssistant::TestConnectionJob).with(deepseek.id)
  end

  it "switches AWS Bedrock to a Bedrock API key when Access Key ID is cleared" do
    bedrock = create(:ai_assistant_provider_settings, provider: "aws_bedrock", api_key: "IAM_SECRET",
                                                      transcribe_active: false, generation_active: false,
                                                      config: { access_key_id: "AKID" }.to_json)

    res = update(provider: "aws_bedrock", api_key: "ABSK-token", access_key_id: "", region: "us-west-2")

    expect(res.success?).to eq(true)
    expect(bedrock.reload).to have_attributes(api_key: "ABSK-token", configured?: true)
    expect(bedrock.config_value(:access_key_id)).to be_nil
    expect(bedrock.config_value(:region)).to eq("us-west-2")
  end

  describe "the last Test connection result" do
    let(:checked_at) { 1.hour.ago.change(usec: 0) }

    before do
      settings.write_config(model: "whisper-1")
      settings.update!(last_health_check_status: "configuration_error", last_health_check_message: "Invalid key",
                       last_health_check_at: checked_at)
    end

    it "is cleared when a save changes the API key" do
      update(api_key: "NEW_SECRET")

      expect(settings.reload).to have_attributes(last_health_check_status: nil, last_health_check_message: nil,
                                                 last_health_check_at: nil)
    end

    it "is cleared when a save changes a setting" do
      update(api_key: "", organization: "org-2")

      expect(settings.reload.last_health_check_status).to be_nil
    end

    it "is kept when a save changes nothing" do
      update(api_key: "", model: "whisper-1")

      expect(settings.reload).to have_attributes(last_health_check_status: "configuration_error",
                                                 last_health_check_message: "Invalid key",
                                                 last_health_check_at: checked_at)
    end

    it "is kept by a jobs-only save" do
      update(transcribe_assignee: "openai_whisper")

      expect(settings.reload.last_health_check_status).to eq("configuration_error")
    end
  end

  it "does not probe a transcription-only vendor after a save" do
    expect {
      update(provider: "aliyun", api_key: "K", access_key_id: "AKID", app_key: "app-1")
    }.not_to have_enqueued_job(AiAssistant::TestConnectionJob)
  end

  it "does not probe after a failed save" do
    AiAssistant::ProviderSettings.delete_all
    expect {
      update(provider: "deepseek", api_key: "")
    }.not_to have_enqueued_job(AiAssistant::TestConnectionJob)
  end

  it "assigns jobs from transcribe_assignee and generation_assignee across vendors" do
    aliyun = create(:ai_assistant_provider_settings,
                    provider: "aliyun",
                    api_key: "AKS",
                    transcribe_active: true,
                    generation_active: false,
                    config: { access_key_id: "AKID", app_key: "app-1" }.to_json)

    res = update(provider: "cursor", api_key: "K",
                 transcribe_assignee: "openai_whisper", generation_assignee: "cursor")

    expect(res.success?).to eq(true)
    expect(settings.reload).to have_attributes(transcribe_active: true, generation_active: false)
    expect(aliyun.reload.transcribe_active).to eq(false)
    cursor = AiAssistant::ProviderSettings.find_by!(provider: "cursor")
    expect(cursor).to have_attributes(generation_active: true, transcribe_active: false)
  end

  it "moves a job from one vendor to another" do
    settings.update!(generation_active: true)
    create(:ai_assistant_provider_settings, provider: "deepseek", api_key: "sk-deep",
                                            transcribe_active: false, generation_active: false)

    expect(update(generation_assignee: "deepseek").success?).to eq(true)

    expect(settings.reload.generation_active).to eq(false)
    expect(AiAssistant::ProviderSettings.find_by!(provider: "deepseek").generation_active).to eq(true)
  end

  it "clears a job when the assignee select is blank" do
    settings.update!(transcribe_active: true, generation_active: true)
    update(api_key: "K", transcribe_assignee: "", generation_assignee: "openai_whisper")
    expect(settings.reload).to have_attributes(transcribe_active: false, generation_active: true)
  end

  it "assigns jobs without requiring the current tab's credentials" do
    AiAssistant::ProviderSettings.for_provider("cursor").update!(api_key: nil)
    res = described_class.call(
      provider: "cursor",
      params: { transcribe_assignee: "openai_whisper", generation_assignee: "" }
    )
    expect(res.success?).to eq(true)
    expect(settings.reload.transcribe_active).to eq(true)
    expect(AiAssistant::ProviderSettings.find_by(provider: "cursor").generation_active).to eq(false)
  end

  it "rejects assigning a job to a provider that is not configured" do
    res = update(api_key: "K", generation_assignee: "cursor")
    expect(res.success?).to eq(false)
    expect(res.errors).to include(I18n.t("ai_assistant.platform_settings.errors.unconfigured_assignee"))
    expect(AiAssistant::ProviderSettings.find_by(provider: "cursor")&.generation_active).not_to eq(true)
  end

  it "rejects transcribe_assignee pointing at a generation-only provider" do
    res = update(api_key: "K", transcribe_assignee: "cursor")
    expect(res.success?).to eq(false)
    expect(res.errors).to include(I18n.t("ai_assistant.platform_settings.errors.transcribe_unsupported"))
    expect(settings.reload.transcribe_active).to eq(false)
  end

  it "rejects generation_assignee pointing at a transcription-only provider" do
    create(:ai_assistant_provider_settings, provider: "aliyun", api_key: "AKS",
                                            transcribe_active: false, generation_active: false,
                                            config: { access_key_id: "AKID", app_key: "app-1" }.to_json)
    res = update(generation_assignee: "aliyun")
    expect(res.success?).to eq(false)
    expect(res.errors).to include(I18n.t("ai_assistant.platform_settings.errors.generation_unsupported"))
    expect(AiAssistant::ProviderSettings.find_by!(provider: "aliyun").generation_active).to eq(false)
  end

  it "rejects an unknown assignee key" do
    res = update(generation_assignee: "nope")
    expect(res.success?).to eq(false)
    expect(res.errors).to include(I18n.t("ai_assistant.platform_settings.errors.unknown_provider"))
  end

  it "does not persist a failed update" do
    AiAssistant::ProviderSettings.delete_all
    described_class.call(provider: "openai_whisper", params: { api_key: "" })
    row = AiAssistant::ProviderSettings.find_by(provider: "openai_whisper")
    expect(row.api_key).to be_blank
  end
end
