# frozen_string_literal: true

# Identity + readiness shared by every AI Assistant vendor spec.
# Host must define `settings` (a configured row for this provider).
#
#   it_behaves_like "an AI Assistant registered provider",
#     key: "cursor", display_name: "Cursor",
#     supports_transcribe: false, supports_generation: true,
#     config_fields: [ :chat_model ]
RSpec.shared_examples "an AI Assistant registered provider" do |key:, display_name:,
                                                                supports_transcribe:,
                                                                supports_generation:,
                                                                supports_images: nil,
                                                                config_fields: nil,
                                                                configured_on_api_key: true|
  it "registers without stealing the default transcribe vendor" do
    expect(AiAssistant::Providers.keys).to include(key.to_sym)
    expect(AiAssistant::Providers.default_key).to eq(:openai_whisper)
    expect(described_class.key).to eq(key.to_s)
    expect(described_class.default_display_name).to eq(display_name)
    expect(described_class.supports_transcribe?).to eq(supports_transcribe)
    expect(described_class.supports_generation?).to eq(supports_generation)
    expect(described_class.supports_images?).to eq(supports_images) unless supports_images.nil?
    if config_fields
      expect(described_class.config_fields.map { |field| field[:name] }).to eq(config_fields)
    end
  end

  if configured_on_api_key
    describe ".configured?" do
      it "is false when api_key is blank" do
        bare = build(:ai_assistant_provider_settings, provider: key, api_key: nil,
                     transcribe_active: false, generation_active: false)
        expect(described_class.configured?(bare)).to eq(false)
      end

      it "is true when api_key is present" do
        expect(described_class.configured?(settings)).to eq(true)
      end
    end
  end
end

# Chat-via-Llm (Providers::LlmChat) coverage shared by every Llm-backed vendor.
# Host must define `settings` and `adapter`. A vendor without a native JSON
# mode gets the JSON contract as a system message instead.
RSpec.shared_examples "an AI Assistant Llm-backed chat" do |llm_provider:, chat_model:, api_key:,
                                                            native_json: true, extra_complete: {}|
  describe "#chat" do
    let(:question) { [ { role: "user", content: "hi" } ] }

    it "returns :success with the assistant text via Llm" do
      messages = native_json ? question : question + [ { role: "system", content: AiAssistant::Providers::Base::JSON_REPLY_FORMAT } ]
      expect(Llm).to receive(:complete).with(
        hash_including({
          provider: llm_provider,
          model: chat_model,
          messages: messages,
          api_key: api_key,
          json: native_json,
          tools: nil
        }.merge(extra_complete))
      ).and_return({ outcome: :success, text: "hello", raw: {} })
      result = adapter.chat(messages: question)
      expect(result[:outcome]).to eq(:success)
      expect(result[:text]).to eq("hello")
    end

    it "passes native tools through and turns JSON mode off" do
      tool = instance_double(AiAssistant::Assistant::Tools::ListCatalog)
      expect(Llm).to receive(:complete).with(hash_including(messages: question, json: false, tools: [ tool ]))
                    .and_return({ outcome: :success, text: "{}", raw: {} })
      adapter.chat(messages: question, tools: [ tool ])
    end

    it "sends plain text without a JSON contract when json: false" do
      expect(Llm).to receive(:complete).with(hash_including(messages: question, json: false))
                    .and_return({ outcome: :success, text: "hello", raw: {} })
      adapter.chat(messages: question, json: false)
    end

    it "lets the caller override the model, sampling and timeout" do
      expect(Llm).to receive(:complete).with(
        hash_including(model: "other-model", temperature: 0.2, max_tokens: 50, request_timeout: 12)
      ).and_return({ outcome: :success, text: "hello", raw: {} })
      adapter.chat(messages: question, model: "other-model", temperature: 0.2, max_tokens: 50, timeout: 12)
    end

    it "gives a reply the long generation timeout by default" do
      expect(Llm).to receive(:complete).with(
        hash_including(request_timeout: AiAssistant::Providers::LlmChat::REQUEST_TIMEOUT)
      ).and_return({ outcome: :success, text: "hello", raw: {} })
      adapter.chat(messages: question)
    end

    it "returns :configuration_error when api_key is missing without calling Llm" do
      settings.api_key = nil
      expect(Llm).not_to receive(:complete)
      expect(adapter.chat(messages: [])[:outcome]).to eq(:configuration_error)
    end

    it "delegates to ScriptedCompletion when the E2E stub is enabled" do
      expect(Llm).not_to receive(:complete)
      result = nil
      with_e2e_assistant_stub do
        result = adapter.chat(messages: [ { role: "user", content: "Create a FooBar entity" } ])
      end
      document = JSON.parse(result[:text])
      expect(result[:outcome]).to eq(:success)
      expect(document["tool"]).to eq("create_entity")
    end
  end
end
