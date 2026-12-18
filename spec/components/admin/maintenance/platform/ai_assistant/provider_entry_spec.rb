# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Platform::AiAssistant::ProviderEntry do
  def provider(key) = AiAssistant::Providers.for(key)

  def row(key, **attrs)
    build(:ai_assistant_provider_settings, provider: key, api_key: "sk-test", config: "{}",
                                           transcribe_active: false, generation_active: false, **attrs)
  end

  def entry(key, settings = row(key), jobs: [])
    described_class.new(provider_class: provider(key), settings: settings, jobs: jobs)
  end

  describe ".build_all" do
    it "pairs every provider with its stored row and the jobs that row holds" do
      rows = { "cursor" => row("cursor", generation_active: true) }
      entries = described_class.build_all([ provider("openai_whisper"), provider("cursor") ], rows)

      expect(entries.map(&:key)).to eq(%w[openai_whisper cursor])
      expect(entries.first.settings).to be_nil
      expect(entries.first.jobs).to eq([])
      expect(entries.last.jobs).to eq([ :generation ])
    end
  end

  describe "#status" do
    it "is not set up without a stored row" do
      expect(entry("cursor", nil).status).to eq(:not_set_up)
    end

    it "is not set up while credentials are missing, whatever an earlier check recorded" do
      settings = row("aws_bedrock", api_key: nil, last_health_check_status: "configuration_error",
                                    last_health_check_message: "This provider is not configured.",
                                    last_health_check_at: 1.hour.ago)
      provider_entry = entry("aws_bedrock", settings)

      expect(provider_entry.status).to eq(:not_set_up)
      expect(provider_entry.health_message).to be_nil
      expect(provider_entry.last_checked_at).to be_nil
    end

    it "maps the last Test connection of a configured provider" do
      expect(entry("cursor", row("cursor", last_health_check_status: "ok")).status).to eq(:connected)
      expect(entry("cursor", row("cursor", last_health_check_status: "configuration_error")).status).to eq(:attention)
      expect(entry("cursor", row("cursor", last_health_check_status: "unreachable")).status).to eq(:attention)
      expect(entry("cursor", row("cursor", last_health_check_status: nil)).status).to eq(:untested)
    end

    it "labels each status with a badge variant" do
      provider_entry = entry("cursor", row("cursor", last_health_check_status: "ok"))

      expect(provider_entry.status_label).to eq(I18n.t("ai_assistant.platform_settings.provider_status.connected"))
      expect(provider_entry.status_variant).to eq(:success)
      expect(entry("cursor", nil).status_variant).to eq(:default)
    end
  end

  describe "#health_message" do
    it "returns the vendor error only while the provider needs attention" do
      failing = row("cursor", last_health_check_status: "configuration_error", last_health_check_message: "Invalid key")
      recovered = row("cursor", last_health_check_status: "ok", last_health_check_message: "Invalid key")

      expect(entry("cursor", failing).health_message).to eq("Invalid key")
      expect(entry("cursor", recovered).health_message).to be_nil
    end
  end

  describe "#supported_jobs" do
    it "lists the jobs the vendor can do" do
      expect(entry("aws_bedrock").supported_jobs).to eq(%i[transcribe generation])
      expect(entry("aliyun").supported_jobs).to eq([ :transcribe ])
      expect(entry("cursor").supported_jobs).to eq([ :generation ])
    end
  end

  describe "#listed_models" do
    it "normalizes the stored model list and skips malformed items" do
      settings = row("cursor")
      settings.write_config(generation_models: [ { "id" => "gpt-5", "display_name" => "GPT-5" }, { "id" => "plain" },
                                                 { "id" => "" }, "junk" ])

      expect(entry("cursor", settings).listed_models).to eq(
        [ { id: "gpt-5", display_name: "GPT-5" }, { id: "plain", display_name: "plain" } ]
      )
    end
  end

  describe "#model_summary" do
    it "shows the listed display name of the stored model" do
      settings = row("cursor")
      settings.write_config(chat_model: "gpt-5", generation_models: [ { "id" => "gpt-5", "display_name" => "GPT-5" } ])

      expect(entry("cursor", settings).model_summary(:generation)).to eq(label: "Chat model", value: "GPT-5")
    end

    it "falls back to the field default, then to the provider default" do
      expect(entry("openai_whisper").model_summary(:transcribe)).to eq(label: "Model", value: "whisper-1")
      expect(entry("cursor").model_summary(:generation)).to eq(
        label: "Chat model", value: I18n.t("ai_assistant.platform_settings.jobs.provider_default")
      )
    end

    it "is nil for a vendor without a model setting for the job" do
      expect(entry("aws_transcribe").model_summary(:transcribe)).to be_nil
    end
  end
end
