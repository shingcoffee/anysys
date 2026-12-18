# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Providers::AwsBedrock do
  let(:settings) do
    build_stubbed(:ai_assistant_provider_settings,
                  provider: "aws_bedrock",
                  api_key: "secret",
                  config: {
                    access_key_id: "AKID",
                    region: "us-west-2",
                    model: "amazon.nova-lite-v1:0",
                    chat_model: "amazon.nova-pro-v1:0"
                  }.to_json)
  end
  let(:adapter) { described_class.new(settings: settings) }
  let(:client) { instance_double(Aws::BedrockRuntime::Client) }
  let(:io) { StringIO.new("fake-wav") }

  def transcribe(filename: "clip.wav", content_type: "audio/wav", language: "en")
    adapter.transcribe(io: io, filename: filename, content_type: content_type, language: language)
  end

  def converse_response(text)
    double("ConverseResponse", to_h: {
      output: { message: { content: [ { text: text } ] } }
    })
  end

  def stub_ffmpeg(stdout_bytes: "RIFFWAV", stderr_bytes: "", success: true)
    status = instance_double(Process::Status, success?: success)
    wait_thr = instance_double(Process::Waiter, value: status)
    allow(Open3).to receive(:popen3) do |*_args, &block|
      stdin = StringIO.new
      stdout = StringIO.new(stdout_bytes)
      stderr = StringIO.new(stderr_bytes)
      block.call(stdin, stdout, stderr, wait_thr)
    end
  end

  before do
    allow(Aws::BedrockRuntime::Client).to receive(:new).and_return(client)
    allow(client).to receive(:converse).and_return(converse_response("hello world"))
  end

  it_behaves_like "an AI Assistant registered provider",
                  key: "aws_bedrock",
                  display_name: "AWS Bedrock",
                  supports_transcribe: true,
                  supports_generation: true,
                  config_fields: [ :access_key_id, :region, :model, :chat_model ]

  describe ".configured?" do
    it "is false when the secret is blank even with an access key id" do
      settings.api_key = nil
      expect(described_class.configured?(settings)).to eq(false)
    end

    it "is true with only a Bedrock API key and no access key id" do
      settings.config = { region: "us-west-2" }.to_json
      expect(described_class.configured?(settings)).to eq(true)
    end
  end

  describe ".field_hint" do
    it "explains the Bedrock API key alternative under both credential inputs" do
      expect(described_class.field_hint(:api_key)).to include("AWS_BEARER_TOKEN_BEDROCK")
      expect(described_class.field_hint(:access_key_id)).to eq(
        I18n.t("ai_assistant.providers.aws_bedrock.hints.access_key_id")
      )
    end

    it "falls back to the platform hint that names the job a model field serves" do
      expect(described_class.field_hint(:model)).to eq(I18n.t("ai_assistant.platform_settings.field_hints.model"))
      expect(described_class.field_hint(:chat_model)).to eq(I18n.t("ai_assistant.platform_settings.field_hints.chat_model"))
      expect(described_class.field_hint(:region)).to be_nil
    end
  end

  context "with a Bedrock API key (AWS_BEARER_TOKEN_BEDROCK) instead of access keys" do
    before { settings.config = { region: "us-west-2", chat_model: "amazon.nova-pro-v1:0" }.to_json }

    it "builds the runtime client with the key as a bearer token and no SigV4 credentials" do
      expect(Aws::BedrockRuntime::Client).to receive(:new) do |**options|
        expect(options).to include(credentials: nil, auth_scheme_preference: [ "httpBearerAuth" ], region: "us-west-2")
        expect(options).not_to include(:access_key_id, :secret_access_key)
        expect(options[:token_provider].token.token).to eq("secret")
        client
      end

      expect(transcribe[:outcome]).to eq(:success)
    end

    it "sends the saved key on the wire even when the server also exports AWS_BEARER_TOKEN_BEDROCK" do
      allow(Aws::BedrockRuntime::Client).to receive(:new).and_call_original
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("AWS_BEARER_TOKEN_BEDROCK").and_return("SERVER-ENV-TOKEN")
      allow(Llm).to receive(:list_models).and_return({ outcome: :success, models: [] })
      ping = stub_request(:post, "https://bedrock-runtime.us-west-2.amazonaws.com/model/amazon.nova-pro-v1:0/converse")
             .with(headers: { "Authorization" => "Bearer secret" })
             .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: {
               output: { message: { role: "assistant", content: [ { text: "pong" } ] } },
               stopReason: "end_turn",
               usage: { inputTokens: 1, outputTokens: 1, totalTokens: 2 },
               metrics: { latencyMs: 1 }
             }.to_json)

      expect(adapter.health_check[:outcome]).to eq(:success)
      expect(ping).to have_been_requested
    end

    it "pings and lists models with the key and a blank access key id" do
      allow(Aws::BedrockRuntime::Client).to receive(:new).with(hash_including(credentials: nil)).and_return(client)
      expect(Llm).to receive(:list_models)
        .with(hash_including(provider: :bedrock, api_key: "secret", access_key_id: "", region: "us-west-2"))
        .and_return({ outcome: :success, models: [] })

      expect(adapter.health_check[:outcome]).to eq(:success)
    end

    it "chats through Llm with the key and a blank access key id" do
      expect(Llm).to receive(:complete)
        .with(hash_including(provider: :bedrock, api_key: "secret", access_key_id: "", model: "amazon.nova-pro-v1:0"))
        .and_return({ outcome: :success, text: "{}", raw: {} })

      expect(adapter.chat(messages: [ { role: "user", content: "hi" } ])[:outcome]).to eq(:success)
    end
  end

  describe "#transcribe" do
    it "returns :success from Converse text and never hits live AWS" do
      expect(client).to receive(:converse) do |params|
        expect(params[:model_id]).to eq("amazon.nova-lite-v1:0")
        content = params[:messages][0][:content]
        audio = content.find { |block| block[:audio] }
        text = content.find { |block| block[:text] }
        expect(audio[:audio][:format]).to eq("wav")
        expect(audio[:audio][:source][:bytes]).to eq("fake-wav")
        expect(text[:text]).to include("Transcribe the spoken audio")
        expect(text[:text]).to include("English")
        converse_response("hello world")
      end
      expect(Aws::BedrockRuntime::Client).to receive(:new).with(hash_including(
        access_key_id: "AKID",
        secret_access_key: "secret",
        region: "us-west-2"
      )).and_return(client)

      result = transcribe
      expect(result[:outcome]).to eq(:success)
      expect(result[:text]).to eq("hello world")
    end

    it "omits the language sentence when language is auto" do
      expect(client).to receive(:converse) do |params|
        text = params[:messages][0][:content].find { |block| block[:text] }[:text]
        expect(text).not_to include("English")
        expect(text).not_to include("Chinese")
        converse_response("ok")
      end
      transcribe(language: "auto")
    end

    it "names Chinese when language is zh-CN" do
      expect(client).to receive(:converse) do |params|
        text = params[:messages][0][:content].find { |block| block[:text] }[:text]
        expect(text).to include("Chinese")
        converse_response("你好")
      end
      expect(transcribe(language: "zh-CN")[:text]).to eq("你好")
    end

    it "does not invoke ffmpeg for a pass-through wav clip" do
      expect(Open3).not_to receive(:popen3)
      transcribe
    end

    it "transcodes webm to wav before Converse" do
      stub_ffmpeg(stdout_bytes: "PCM-WAV")
      expect(client).to receive(:converse) do |params|
        audio = params[:messages][0][:content].find { |block| block[:audio] }
        expect(audio[:audio][:format]).to eq("wav")
        expect(audio[:audio][:source][:bytes]).to eq("PCM-WAV")
        converse_response("ok")
      end
      adapter.transcribe(io: StringIO.new("webm-bytes"), filename: "clip.webm",
                         content_type: "audio/webm", language: "auto")
    end

    it "returns :empty when Converse returns blank text" do
      allow(client).to receive(:converse).and_return(converse_response("  "))
      expect(transcribe[:outcome]).to eq(:empty)
    end

    it "returns :configuration_error when credentials are missing without calling AWS" do
      settings.api_key = nil
      expect(Aws::BedrockRuntime::Client).not_to receive(:new)
      expect(transcribe[:outcome]).to eq(:configuration_error)
    end

    it "maps AccessDenied to :configuration_error" do
      error = Aws::BedrockRuntime::Errors::AccessDeniedException.new(nil, "denied")
      allow(error).to receive(:context).and_return(nil)
      allow(client).to receive(:converse).and_raise(error)
      expect(transcribe[:outcome]).to eq(:configuration_error)
    end

    it "maps networking failures to :unreachable" do
      allow(client).to receive(:converse).and_raise(Seahorse::Client::NetworkingError.new(StandardError.new("down")))
      result = transcribe
      expect(result[:outcome]).to eq(:unreachable)
    end

    it "maps a missing ffmpeg binary to :configuration_error" do
      allow(Open3).to receive(:popen3).and_raise(Errno::ENOENT, "ffmpeg")
      result = adapter.transcribe(io: StringIO.new("webm"), filename: "clip.webm",
                                  content_type: "audio/webm", language: "auto")
      expect(result[:outcome]).to eq(:configuration_error)
    end
  end

  it_behaves_like "an AI Assistant Llm-backed chat",
                  llm_provider: :bedrock,
                  chat_model: "amazon.nova-pro-v1:0",
                  api_key: "secret",
                  native_json: false,
                  extra_complete: { access_key_id: "AKID", region: "us-west-2" }

  describe "reply limit" do
    let(:question) { [ { role: "user", content: "hi" } ] }

    it "asks Converse for the most the chat model may write" do
      allow(Llm).to receive(:max_output_tokens).with(provider: :bedrock, model: "amazon.nova-pro-v1:0").and_return(10_000)
      expect(Llm).to receive(:complete).with(hash_including(model: "amazon.nova-pro-v1:0", max_tokens: 10_000))
                    .and_return({ outcome: :success, text: "{}", raw: {} })

      adapter.chat(messages: question)
    end

    it "uses Bedrock's own limit for a model the registry understates, with or without a cross-region prefix" do
      expect(described_class.max_output_tokens("amazon.nova-2-lite-v1:0")).to eq(65_535)
      expect(described_class.max_output_tokens("us.amazon.nova-2-lite-v1:0")).to eq(65_535)
      expect(described_class.max_output_tokens("global.amazon.nova-2-lite-v1:0")).to eq(65_535)
    end

    it "keeps the endpoint default for a chat model the registry doesn't know" do
      settings.config = { access_key_id: "AKID", region: "us-west-2", chat_model: "custom.unknown-v1:0" }.to_json
      expect(Llm).to receive(:complete).with(hash_including(model: "custom.unknown-v1:0", max_tokens: nil))
                    .and_return({ outcome: :success, text: "{}", raw: {} })

      adapter.chat(messages: question)
    end
  end

  describe "#health_check" do
    let(:listed) { [ { "id" => "amazon.nova-pro-v1:0", "display_name" => "Nova Pro" } ] }

    before { allow(Llm).to receive(:list_models).and_return({ outcome: :success, models: listed }) }

    it "probes via a text Converse ping instead of audio transcribe, then lists the models" do
      expect(adapter).not_to receive(:transcribe)
      expect(client).to receive(:converse) do |params|
        expect(params[:model_id]).to eq("amazon.nova-pro-v1:0")
        expect(params[:messages][0][:content]).to eq([ { text: "ping" } ])
        converse_response("pong")
      end
      expect(Llm).to receive(:list_models).with(hash_including(provider: :bedrock, access_key_id: "AKID", region: "us-west-2"))

      expect(adapter.health_check).to include(outcome: :success, models: listed)
    end

    it "does not list models when the ping fails" do
      error = Aws::BedrockRuntime::Errors::AccessDeniedException.new(nil, "denied")
      allow(error).to receive(:context).and_return(nil)
      allow(client).to receive(:converse).and_raise(error)
      expect(Llm).not_to receive(:list_models)

      expect(adapter.health_check[:outcome]).to eq(:configuration_error)
    end

    it "treats a blank Converse reply as credentials OK" do
      allow(client).to receive(:converse).and_return(converse_response("  "))
      expect(adapter).not_to receive(:transcribe)
      expect(adapter.health_check[:outcome]).to eq(:success)
    end

    it "returns :configuration_error when credentials are missing without calling AWS" do
      settings.api_key = nil
      expect(Aws::BedrockRuntime::Client).not_to receive(:new)
      expect(adapter.health_check[:outcome]).to eq(:configuration_error)
    end

    it "maps AccessDenied to :configuration_error" do
      error = Aws::BedrockRuntime::Errors::AccessDeniedException.new(nil, "denied")
      allow(error).to receive(:context).and_return(nil)
      allow(client).to receive(:converse).and_raise(error)
      expect(adapter.health_check[:outcome]).to eq(:configuration_error)
    end
  end
end
