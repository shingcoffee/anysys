# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Platform::AiAssistant::ProviderPanelComponent, type: :component do
  def row(key, **attrs)
    build(:ai_assistant_provider_settings, provider: key, api_key: "sk-secret-value", config: "{}",
                                           transcribe_active: false, generation_active: false, **attrs)
  end

  def render_panel(key, settings, form_settings: settings, errors: [])
    entry = Admin::Maintenance::Platform::AiAssistant::ProviderEntry.new(
      provider_class: AiAssistant::Providers.for(key), settings: settings
    )
    render_inline(described_class.new(entry: entry, settings: form_settings, errors: errors,
                                      form_path: "/settings?provider=#{key}",
                                      test_connection_path: "/settings/test_connection?provider=#{key}"))
  end

  def fieldset(key) = page.find("fieldset[data-fieldset='#{key}']")
  def field(name)   = page.find("[data-field='ai_assistant_provider_settings_#{name}']")

  describe "header" do
    it "names the provider with its status and the jobs it supports" do
      render_panel("aws_bedrock", row("aws_bedrock", last_health_check_status: "ok", last_health_check_at: 2.hours.ago))

      header = page.find("header")
      expect(header).to have_css("h3", text: "AWS Bedrock")
      expect(header).to have_css("[data-provider-status='connected']",
                                 text: I18n.t("ai_assistant.platform_settings.provider_status.connected"))
      expect(header).to have_text(I18n.t("ai_assistant.platform_settings.supports",
                                         jobs: "Audio Transcribe · Entity/Flowchart generation"))
      expect(header.find("[data-health-checked]")).to have_text(
        I18n.t("ai_assistant.platform_settings.status.checked_ago", time: "about 2 hours")
      )
    end

    it "offers Test connection for a configured provider, labelled while it runs" do
      render_panel("cursor", row("cursor"))

      expect(page).to have_css("form[action='/settings/test_connection?provider=cursor'] " \
                               "button[data-turbo-submits-with='#{I18n.t("comp_payments.test_connection.testing")}']",
                               text: I18n.t("ai_assistant.platform_settings.test.button"))
    end

    it "shows the vendor error while the provider needs attention" do
      render_panel("cursor", row("cursor", last_health_check_status: "configuration_error",
                                           last_health_check_message: "Invalid User API Key"))

      expect(page).to have_css("[data-provider-status='attention']")
      expect(page).to have_css("[data-health-error]", text: "Invalid User API Key")
    end

    it "treats a provider without credentials as not set up, hiding stale errors and Test connection" do
      render_panel("aws_bedrock", row("aws_bedrock", api_key: nil, last_health_check_status: "configuration_error",
                                                     last_health_check_message: "This provider is not configured.",
                                                     last_health_check_at: 1.minute.ago))

      expect(page).to have_css("[data-provider-status='not_set_up']")
      expect(page).not_to have_css("[data-health-error]")
      expect(page).not_to have_css("[data-health-checked]")
      expect(page).not_to have_button(I18n.t("ai_assistant.platform_settings.test.button"))
      expect(page).to have_text(I18n.t("ai_assistant.platform_settings.setup_hint"))
    end
  end

  describe "form" do
    it "posts the vendor section as a PATCH" do
      render_panel("cursor", row("cursor"))

      expect(page).to have_css("form[action='/settings?provider=cursor'][data-provider-form='cursor']")
      expect(page).to have_css("input[name='section'][value='vendor']", visible: :all)
      expect(page).to have_css("input[name='_method'][value='patch']", visible: :all)
      expect(page).to have_button(I18n.t("ai_assistant.platform_settings.save"))
      expect(page).not_to have_text(I18n.t("ai_assistant.platform_settings.setup_hint"))
    end

    it "groups credential-like fields apart from configuration" do
      render_panel("aws_bedrock", row("aws_bedrock"))

      expect(fieldset(:credentials)).to have_css("legend", text: I18n.t("ai_assistant.platform_settings.credentials_section"))
      expect(fieldset(:credentials)).to have_css("input[name='ai_assistant_provider_settings[api_key]']")
      expect(fieldset(:credentials)).to have_css("input[name='ai_assistant_provider_settings[access_key_id]']")
      expect(fieldset(:configuration)).to have_css("legend", text: I18n.t("ai_assistant.platform_settings.configuration_section"))
      %w[region model chat_model].each do |name|
        expect(fieldset(:configuration)).to have_css("input[name='ai_assistant_provider_settings[#{name}]']")
      end
    end

    it "keeps a stored API key secret, explaining that a blank input keeps it" do
      render_panel("cursor", row("cursor"))

      input = page.find("input#ai_assistant_provider_settings_api_key")
      expect(input[:type]).to eq("password")
      expect(input[:value]).to be_blank
      expect(input[:placeholder]).to eq(I18n.t("ai_assistant.platform_settings.secret_placeholder"))
      expect(field(:api_key)).to have_text(I18n.t("ai_assistant.platform_settings.keep_hint"))
      expect(page.native.to_html).not_to include("sk-secret-value")
    end

    it "never echoes a password-type config field" do
      allow(AiAssistant::Providers::Cursor).to receive(:config_fields)
        .and_return([ { name: :api_secret, label: "API Secret", type: :password } ])
      settings = row("cursor")
      settings.write_config(api_secret: "STORED-SECRET-VALUE")

      render_panel("cursor", settings)

      expect(fieldset(:credentials)).to have_css("input[type='password'][name='ai_assistant_provider_settings[api_secret]']" \
                                                 "[placeholder='#{I18n.t("ai_assistant.platform_settings.secret_placeholder")}']")
      expect(page.native.to_html).not_to include("STORED-SECRET-VALUE")
    end

    it "shows no keep hint before a key is stored" do
      render_panel("cursor", row("cursor", api_key: nil))

      expect(page.find("input#ai_assistant_provider_settings_api_key")[:placeholder]).to be_blank
      expect(page).not_to have_text(I18n.t("ai_assistant.platform_settings.keep_hint"))
    end

    it "explains the Bedrock API key option under the secret and Access Key ID inputs" do
      render_panel("aws_bedrock", row("aws_bedrock", api_key: nil))

      expect(field(:api_key)).to have_text(I18n.t("ai_assistant.providers.aws_bedrock.hints.api_key"))
      expect(field(:access_key_id)).to have_text(I18n.t("ai_assistant.providers.aws_bedrock.hints.access_key_id"))
    end

    it "says which job each model field serves" do
      render_panel("aws_bedrock", row("aws_bedrock"))

      expect(field(:model)).to have_text(I18n.t("ai_assistant.platform_settings.field_hints.model"))
      expect(field(:chat_model)).to have_text(I18n.t("ai_assistant.platform_settings.field_hints.chat_model"))
      expect(field(:region)).not_to have_css("p.text-caption")
    end

    it "fills plain fields with the stored value or the vendor default" do
      settings = row("aws_bedrock")
      settings.write_config(region: "eu-west-1")
      render_panel("aws_bedrock", settings)

      expect(page.find("input[name='ai_assistant_provider_settings[region]']")[:value]).to eq("eu-west-1")
      expect(page.find("input[name='ai_assistant_provider_settings[model]']")[:value]).to eq("amazon.nova-lite-v1:0")
    end

    it "suggests the listed models while keeping a stored id that is no longer listed" do
      settings = row("cursor")
      settings.write_config(chat_model: "stale-id", generation_models: [ { "id" => "composer", "display_name" => "Composer" } ])
      render_panel("cursor", settings)

      input = page.find("input[name='ai_assistant_provider_settings[chat_model]']")
      expect(input[:value]).to eq("stale-id")
      expect(input[:list]).to eq("ai_assistant_provider_settings_chat_model_suggestions")
      expect(input[:placeholder]).to eq(I18n.t("ai_assistant.platform_settings.jobs.provider_default"))
      expect(page).to have_css("datalist#ai_assistant_provider_settings_chat_model_suggestions option[value='composer']",
                               text: "Composer", visible: :all)
      expect(page).not_to have_text(I18n.t("ai_assistant.platform_settings.jobs.cursor_models_empty"))
    end

    it "still takes a typed model id before any models are listed" do
      render_panel("cursor", row("cursor"))

      expect(page).to have_css("input[name='ai_assistant_provider_settings[chat_model]']")
      expect(page).not_to have_css("datalist", visible: :all)
      expect(page).to have_text(I18n.t("ai_assistant.platform_settings.jobs.cursor_models_empty"))
    end

    it "re-renders submitted values and errors after a failed save while the header keeps the stored status" do
      stored = row("deepseek", api_key: nil)
      submitted = row("deepseek", api_key: nil)
      submitted.write_config(chat_model: "submitted-model")

      render_panel("deepseek", stored, form_settings: submitted, errors: [ "API Key can't be blank." ])

      expect(page).to have_text("API Key can't be blank.")
      expect(page.find("input[name='ai_assistant_provider_settings[chat_model]']")[:value]).to eq("submitted-model")
      expect(page).to have_css("[data-provider-status='not_set_up']")
    end
  end
end
