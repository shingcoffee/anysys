# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Providers::OpenaiCompatible do
  let(:settings) do
    build_stubbed(:ai_assistant_provider_settings,
                  provider: "openai_compatible",
                  api_key: "sk-compat",
                  transcribe_active: false,
                  generation_active: true,
                  config: { base_url: "https://api.x.ai/v1", chat_model: "grok-4" }.to_json)
  end
  let(:adapter) { described_class.new(settings: settings) }

  it_behaves_like "an AI Assistant generation-only Llm provider",
                  key: "openai_compatible",
                  display_name: "OpenAI-compatible",
                  llm_provider: :openai,
                  chat_model: "grok-4",
                  api_key: "sk-compat",
                  native_json: false,
                  config_fields: [ :base_url, :chat_model ],
                  extra_complete: { api_base: "https://api.x.ai/v1" }

  describe ".configured?" do
    it "needs the base URL" do
      settings.config = { chat_model: "grok-4" }.to_json
      expect(described_class.configured?(settings)).to eq(false)
    end

    it "needs an http(s) base URL with a host" do
      [ "file:///etc/passwd", "api.x.ai/v1", "https://", "http://[bad" ].each do |url|
        settings.config = { base_url: url, chat_model: "grok-4" }.to_json
        expect(described_class.configured?(settings)).to eq(false), url
      end
      settings.config = { base_url: "http://vllm.internal:8000/v1", chat_model: "grok-4" }.to_json
      expect(described_class.configured?(settings)).to eq(true)
    end

    it "needs the chat model, since the endpoint has no default" do
      settings.config = { base_url: "https://api.x.ai/v1" }.to_json
      expect(described_class.configured?(settings)).to eq(false)
    end
  end
end
