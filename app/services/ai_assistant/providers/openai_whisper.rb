# frozen_string_literal: true

require "openai"

# AiAssistant::Providers (registry) is referenced by `register!` / `default!`
# at class-body load time. Force-load it so this file is safe to require in
# isolation (eager load may hit openai_whisper.rb before providers.rb).
require_relative "../providers"

module AiAssistant
  module Providers
    # OpenAI: Whisper transcription via the ruby-openai gem, chat via Llm.
    # Controllers and Puma request threads must never construct
    # OpenAI::Client, except the platform-owner "Test connection" probe
    # (#health_check), which runs live.
    class OpenaiWhisper < Base
      include LlmChat

      DEFAULT_MODEL = "whisper-1"
      DEFAULT_CHAT_MODEL = "gpt-4o-mini"

      # ruby-openai only sets Faraday's read timeout, and defaults it to 120s
      # from its global configuration — long enough for one hung vendor call to
      # hold a Solid Queue worker for two minutes, with no connect timeout at
      # all. Both are pinned explicitly here, in line with the open/read
      # timeouts the Aliyun provider sets.
      OPEN_TIMEOUT = 5
      TRANSCRIBE_TIMEOUT = 60

      # A 429 is transient; every other 4xx is this app's request or credentials.
      RETRYABLE_CLIENT_STATUS = 429

      class << self
        def key                  = "openai_whisper"
        def default_display_name = "OpenAI Whisper"

        def config_fields
          [
            { name: :model, label: "Model", type: :string, default: DEFAULT_MODEL },
            { name: :chat_model, label: "Chat model", type: :string, default: DEFAULT_CHAT_MODEL },
            { name: :organization, label: "Organization", type: :string }
          ]
        end

        def configured?(settings)
          settings.api_key.present?
        end

        def supports_transcribe? = true
        def default_chat_model   = DEFAULT_CHAT_MODEL
      end

      register!
      default!

      def transcribe(io:, filename:, content_type:, language: nil)
        return unavailable unless self.class.configured?(settings)

        parameters = {
          model: settings.config_value(:model, DEFAULT_MODEL).presence || DEFAULT_MODEL,
          file: io
        }
        mapped = mapped_language(language)
        parameters[:language] = mapped if mapped

        response = client.audio.transcribe(parameters: parameters)
        text = extract_text(response)
        if text.blank?
          { outcome: :empty, text: nil, raw: response }
        else
          { outcome: :success, text: text, raw: response }
        end
      rescue Faraday::Error => e
        map_faraday(e)
      end

      # The silent-WAV probe proves the Whisper model as well as the key; the
      # listed models then fill the chat model suggestions.
      def health_check
        result = transcribe_probe
        return result unless %i[success empty].include?(result[:outcome])

        result.merge(models: listed_models)
      end

      private

      def llm_options
        { provider: :openai, api_key: settings.api_key, organization: settings.config_value(:organization) }
      end

      def client
        opts = { access_token: settings.api_key, request_timeout: TRANSCRIBE_TIMEOUT }
        org = settings.config_value(:organization).presence
        opts[:organization_id] = org if org
        # The gem exposes no connect-timeout option, so reach the Faraday
        # connection through its documented middleware hook.
        OpenAI::Client.new(opts) { |connection| connection.options.open_timeout = OPEN_TIMEOUT }
      end

      def mapped_language(language)
        code = language.to_s.strip
        return nil if code.blank? || code == "auto"
        return "zh" if code == "zh-CN"

        code
      end

      def extract_text(response)
        case response
        when Hash then (response["text"] || response[:text]).to_s.strip
        else response.to_s.strip
        end
      end

      # ruby-openai installs Faraday's `raise_error` middleware, so every HTTP
      # failure surfaces as a Faraday::Error subclass carrying #response_status,
      # and connect/read timeouts surface as Faraday::TimeoutError with none.
      # Any 4xx other than 429 is the caller's own request or credentials — a
      # bad model name (404) is a configuration problem, not vendor downtime.
      # 429 and 5xx are transient, so they stay :unreachable and the widget
      # tells the user to retry.
      def map_faraday(error)
        status = faraday_status(error)
        raw = { "error" => error.message, "status" => status }
        if status != RETRYABLE_CLIENT_STATUS && (400..499).cover?(status)
          { outcome: :configuration_error, text: nil, raw: raw }
        else
          { outcome: :unreachable, text: nil, raw: raw }
        end
      end

      def faraday_status(error)
        if error.respond_to?(:response_status) && error.response_status
          error.response_status.to_i
        elsif error.respond_to?(:response) && error.response.is_a?(Hash)
          error.response[:status].to_i
        else
          0
        end
      end
    end
  end
end
