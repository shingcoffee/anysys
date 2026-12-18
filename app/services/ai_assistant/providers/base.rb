# frozen_string_literal: true

module AiAssistant
  module Providers
    # Abstract base class for an AI Assistant vendor. A vendor file declares:
    #
    #   - `key` — stable identifier, the ProviderSettings row key
    #   - `default_display_name` — English fallback for `ai_assistant.providers.<key>.name`
    #   - `config_fields` — vendor fields the platform-owner form renders, stored
    #     in ProviderSettings#config_json
    #   - `configured?(settings)` — whether the row is ready to use
    #   - the jobs it does: `supports_transcribe?` and/or `supports_generation?`
    #   - transcription: #transcribe(io:, filename:, content_type:, language:)
    #   - generation: include LlmChat (any ruby_llm provider), or implement the
    #     private #complete(messages:, **options) hook
    #
    # Every call returns { outcome:, text:, raw: }, where outcome is :success,
    # :empty, :configuration_error or :unreachable (#chat may also return
    # :budget_exceeded).
    class Base
      include VendorPlugin.mixin(
        i18n_prefix: "ai_assistant.providers",
        registry:    AiAssistant::Providers,
        inject:      :settings,
        credential_fallback: ->(name) { I18n.t("ai_assistant.platform_settings.#{name}") }
      )

      # A vendor without a JSON response mode gets the output contract in the
      # prompt instead. Long single-line replies tend to end with one bracket
      # too many; indentation keeps the nesting depth visible.
      JSON_REPLY_FORMAT = <<~TEXT.strip
        Reply with one JSON object and nothing else: no code fence and no text before or after it.
        Indent it with two spaces and put each key on its own line, so every closing } or ] sits at
        the indentation of the line that opened it. The reply ends with the } that closes the
        top-level object; nothing follows it.
      TEXT

      class << self
        def supports_transcribe?   = false
        def supports_generation?   = false
        def supports_images?       = true
        # Whether #chat accepts ruby_llm tool definitions. A vendor that does
        # not gets the same turn with the tools described in the prompt.
        def supports_native_tools? = false
        # Whether #chat honours `on_chunk`. A vendor that does not still
        # returns the same result; the panel shows progress steps instead of
        # a live preview.
        def supports_streaming?    = false

        # Help shown under a settings-form input (the api_key or a config
        # field): the vendor's own hint, else the platform-wide one for that
        # field name, else nil.
        def field_hint(name)
          I18n.t("ai_assistant.providers.#{key}.hints.#{name}", default: nil) ||
            I18n.t("ai_assistant.platform_settings.field_hints.#{name}", default: nil)
        end
      end

      def transcribe(io:, filename:, content_type:, language: nil) # rubocop:disable Lint/UnusedMethodArgument
        unavailable
      end

      # @param options [Hash] tools:, json: (reply must be one JSON object;
      #   defaults to true without tools), model: (overrides the configured
      #   chat model), temperature:, max_tokens:, timeout:, on_chunk:,
      #   before_request:, before_tool_call:. A vendor ignores what it can't use.
      def chat(messages:, **options)
        return unavailable unless self.class.configured?(settings)
        return AiAssistant::ScriptedCompletion.call(messages: messages) if AiAssistant::ScriptedCompletion.enabled?

        complete(messages: messages, **options)
      end

      # The platform-owner "Test connection" probe, run live on the request.
      # Transcription vendors send a silent WAV; generation vendors override
      # it and may return `models:` (the chat models the account can use).
      def health_check
        self.class.supports_transcribe? ? transcribe_probe : unavailable
      end

      private

      def transcribe_probe
        probe = StringIO.new(silence_wav)
        probe.set_encoding(Encoding::BINARY)
        transcribe(io: probe, filename: "probe.wav", content_type: "audio/wav")
      end

      def complete(messages:, **) # rubocop:disable Lint/UnusedMethodArgument
        unavailable
      end

      def outcome_hash(outcome, raw = nil, text: nil, **extra)
        { outcome: outcome, text: text, raw: raw, **extra }
      end

      def unavailable = outcome_hash(:configuration_error)

      def failure(outcome, error) = outcome_hash(outcome, { "error" => error.message })

      # :success with +text+, or :empty when there is none.
      def transcript(text, raw) = text.present? ? outcome_hash(:success, raw, text: text) : outcome_hash(:empty, raw)

      def read_bytes(io) = io.respond_to?(:read) ? io.read : io.to_s

      def chat_model(default = nil)
        settings.config_value(:chat_model).presence || default
      end

      def silence_wav
        sample_count = 1600
        data_size = sample_count * 2
        header = [
          "RIFF", 36 + data_size, "WAVE", "fmt ", 16, 1, 1, 8000, 16_000, 2, 16,
          "data", data_size
        ].pack("A4VA4A4VvvVVvva4V")
        header + ("\x00" * data_size)
      end
    end
  end
end
