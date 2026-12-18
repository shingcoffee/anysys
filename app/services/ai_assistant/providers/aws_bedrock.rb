# frozen_string_literal: true

require "open3"
require "timeout"
require "aws-sdk-bedrockruntime"

# AiAssistant::Providers (registry) is referenced by `register!` at
# class-body load time. Force-load it so this file is safe to require in
# isolation (eager load may hit this file before providers.rb).
require_relative "../providers"

module AiAssistant
  module Providers
    # AWS Bedrock Converse. Transcription sends the clip as an audio content
    # block (Nova understands wav/mp3/ogg/aac/flac/mp4; other containers are
    # ffmpeg'd to wav). Generation goes through Llm / RubyLLM :bedrock; the
    # Converse API has no JSON response mode.
    # The encrypted api_key is the Secret Access Key when Access Key ID is set,
    # otherwise a Bedrock API key (AWS_BEARER_TOKEN_BEDROCK) sent as a bearer
    # token.
    # Controllers and Puma request threads must never construct this client,
    # except the platform-owner "Test connection" probe (#health_check), which
    # runs live.
    class AwsBedrock < Base
      include LlmChat

      DEFAULT_REGION = "us-east-1"
      DEFAULT_MODEL = "amazon.nova-lite-v1:0"
      DEFAULT_CHAT_MODEL = "amazon.nova-lite-v1:0"
      # Bedrock's own reply limits for models RubyLLM's registry understates
      # (it lists Nova 2 Lite at 4,096), keyed without the cross-region
      # inference profile prefix.
      OUTPUT_LIMITS = { "amazon.nova-2-lite-v1:0" => 65_535 }.freeze
      INFERENCE_PROFILE = /\A(?:us|eu|apac|global|au|jp|ca|us-gov)\./
      OPEN_TIMEOUT = 5
      CLIENT_TIMEOUT = 60
      SAMPLE_RATE_HZ = 16_000
      RETRYABLE_CLIENT_STATUS = 429
      TRANSCRIBE_PROMPT =
        "Transcribe the spoken audio. Return only the transcript text with no quotes or commentary."
      PASS_THROUGH_FORMATS = %w[wav mp3 ogg opus aac flac mp4].freeze
      FFMPEG_WAV = [
        "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error",
        "-i", "pipe:0",
        "-f", "wav", "-acodec", "pcm_s16le",
        "-ac", "1", "-ar", SAMPLE_RATE_HZ.to_s,
        "pipe:1"
      ].freeze

      class << self
        def key                  = "aws_bedrock"
        def default_display_name = "AWS Bedrock"

        def config_fields
          [
            { name: :access_key_id, label: "Access Key ID", type: :string },
            { name: :region,        label: "Region",        type: :string, default: DEFAULT_REGION },
            { name: :model,         label: "Model",         type: :string, default: DEFAULT_MODEL },
            { name: :chat_model,    label: "Chat model",    type: :string, default: DEFAULT_CHAT_MODEL }
          ]
        end

        def configured?(settings)
          settings.api_key.present?
        end

        def supports_transcribe? = true
        def native_json?         = false
        def default_chat_model   = DEFAULT_CHAT_MODEL

        # Converse stops a reply at the model's default limit (2,000 tokens on
        # Nova, 1,000 on Nova 2) unless the request asks for more, which cuts a
        # sub-system build's JSON documents off mid-object.
        def max_output_tokens(model)
          OUTPUT_LIMITS[model.to_s.sub(INFERENCE_PROFILE, "")] || Llm.max_output_tokens(provider: :bedrock, model: model)
        end
      end

      register!

      def transcribe(io:, filename:, content_type:, language: nil)
        return unavailable unless self.class.configured?(settings)

        bytes, format = audio_payload(io, filename, content_type)
        response = runtime_client.converse(converse_params(bytes, format, language))
        transcript(extract_text(response), raw_of(response))
      rescue TranscodeFailed => e
        failure(:configuration_error, e)
      rescue Timeout::Error => e
        failure(:unreachable, e)
      rescue Aws::Errors::MissingCredentialsError => e
        failure(:configuration_error, e)
      rescue Aws::BedrockRuntime::Errors::ServiceError, Aws::Errors::ServiceError => e
        map_aws_error(e)
      rescue Seahorse::Client::NetworkingError, Aws::Errors::NoSuchEndpointError => e
        failure(:unreachable, e)
      rescue Errno::ENOENT => e
        failure(:configuration_error, e)
      end

      # Nova Lite/Pro v1 reject Converse `audio` blocks (Sonic / Nova 2 Omni
      # only). A silent-WAV #transcribe therefore always 4xx's on the default
      # model, which Test connection would misread as bad credentials. Ping
      # with text instead — same keys, modality the chat model accepts.
      def health_check
        return unavailable unless self.class.configured?(settings)

        response = runtime_client.converse(health_converse_params)
        outcome_hash(:success, raw_of(response), models: listed_models)
      rescue Timeout::Error => e
        failure(:unreachable, e)
      rescue Aws::Errors::MissingCredentialsError => e
        failure(:configuration_error, e)
      rescue Aws::BedrockRuntime::Errors::ServiceError, Aws::Errors::ServiceError => e
        map_aws_error(e)
      rescue Seahorse::Client::NetworkingError, Aws::Errors::NoSuchEndpointError => e
        failure(:unreachable, e)
      end

      private

      def llm_options
        { provider: :bedrock, api_key: settings.api_key, access_key_id: access_key_id, region: region }
      end

      def region = settings.config_value(:region, DEFAULT_REGION).presence || DEFAULT_REGION

      def access_key_id = settings.config_value(:access_key_id).to_s

      def runtime_client
        @runtime_client ||= Aws::BedrockRuntime::Client.new(
          **client_credentials,
          region: region,
          http_open_timeout: OPEN_TIMEOUT,
          http_read_timeout: CLIENT_TIMEOUT
        )
      end

      # `credentials: nil` keeps the SDK from walking its default credential
      # chain (instance metadata included) for SigV4 keys a bearer call never uses.
      def client_credentials
        return { access_key_id: access_key_id, secret_access_key: settings.api_key.to_s } if access_key_id.present?

        {
          credentials: nil,
          token_provider: Aws::StaticTokenProvider.new(settings.api_key.to_s),
          auth_scheme_preference: [ "httpBearerAuth" ]
        }
      end

      def audio_payload(io, filename, content_type)
        bytes = read_bytes(io)
        format = SpeechToText::AudioFormats.vendor_format(
          :bedrock, filename: filename, content_type: content_type
        )
        return [ bytes, format ] if PASS_THROUGH_FORMATS.include?(format)

        [ transcode_wav(bytes), "wav" ]
      end

      def transcode_wav(bytes)
        Timeout.timeout(CLIENT_TIMEOUT) do
          Open3.popen3(*FFMPEG_WAV) do |stdin, stdout, stderr, wait_thr|
            stdin.binmode
            stdout.binmode
            stderr.binmode
            writer = Thread.new do
              stdin.write(bytes)
            rescue Errno::EPIPE
              nil
            ensure
              stdin.close
            end
            err_reader = Thread.new { stderr.read }
            wav = stdout.read
            writer.join(2) if writer.alive?
            err_reader.join(2) if err_reader.alive?
            status = wait_thr.value
            err = err_reader.value.to_s
            unless status&.success?
              raise TranscodeFailed, err.presence || "ffmpeg failed"
            end
            raise TranscodeFailed, "ffmpeg produced no audio" if wav.blank?

            wav
          end
        end
      end

      def converse_params(bytes, format, language)
        {
          model_id: settings.config_value(:model, DEFAULT_MODEL).presence || DEFAULT_MODEL,
          messages: [
            {
              role: "user",
              content: [
                { audio: { format: format, source: { bytes: bytes } } },
                { text: transcribe_prompt(language) }
              ]
            }
          ]
        }
      end

      def health_converse_params
        {
          model_id: settings.config_value(:chat_model, DEFAULT_CHAT_MODEL).presence || DEFAULT_CHAT_MODEL,
          messages: [ { role: "user", content: [ { text: "ping" } ] } ]
        }
      end

      def transcribe_prompt(language)
        mapped = mapped_language(language)
        return TRANSCRIBE_PROMPT unless mapped

        "#{TRANSCRIBE_PROMPT} The speech is in #{mapped}."
      end

      def mapped_language(language)
        code = language.to_s.strip
        return nil if code.blank? || code == "auto"
        return "English" if code == "en"
        return "Chinese" if code == "zh-CN"

        code
      end

      def extract_text(response)
        payload = response.respond_to?(:to_h) ? response.to_h : {}
        payload = payload.deep_symbolize_keys if payload.respond_to?(:deep_symbolize_keys)
        Array(payload.dig(:output, :message, :content)).filter_map do |block|
          next unless block.is_a?(Hash)

          block[:text].to_s
        end.join.strip
      end

      def raw_of(response)
        response.respond_to?(:to_h) ? response.to_h : response
      end

      def map_aws_error(error)
        status = error.respond_to?(:context) ? error.context&.http_response&.status_code.to_i : 0
        outcome_hash(client_error?(error, status) ? :configuration_error : :unreachable, { "error" => error.message, "status" => status })
      end

      def client_error?(error, status)
        return false if status == RETRYABLE_CLIENT_STATUS
        return true if status.between?(400, 499)
        return true if error.is_a?(Aws::Errors::MissingCredentialsError)

        codes = %w[
          AccessDenied AccessDeniedException InvalidAccessKeyId InvalidClientTokenId
          SignatureDoesNotMatch UnrecognizedClient UnrecognizedClientException
          ValidationException ResourceNotFoundException
        ]
        code = error.respond_to?(:code) ? error.code.to_s : ""
        codes.include?(code) || codes.include?(error.class.name.split("::").last)
      end

      class TranscodeFailed < StandardError; end
    end
  end
end
