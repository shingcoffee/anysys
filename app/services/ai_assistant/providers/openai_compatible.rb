# frozen_string_literal: true

# AiAssistant::Providers (registry) is referenced by `register!` at
# class-body load time. Force-load it so this file is safe to require in
# isolation (eager load may hit this file before providers.rb).
require_relative "../providers"

module AiAssistant
  module Providers
    # Any endpoint that speaks the OpenAI Chat Completions API (xAI, OpenRouter,
    # Gemini's OpenAI endpoint, a self-hosted vLLM or Ollama, ...), via Llm /
    # RubyLLM :openai at the configured base URL. Generation only. Not every
    # such endpoint has a JSON response mode, so the JSON contract travels in
    # the prompt.
    class OpenaiCompatible < Base
      include LlmChat

      class << self
        def key                  = "openai_compatible"
        def default_display_name = "OpenAI-compatible"

        def config_fields
          [
            { name: :base_url, label: "Base URL", type: :string, required: true },
            { name: :chat_model, label: "Chat model", type: :string, required: true }
          ]
        end

        def configured?(settings)
          settings.api_key.present? && http_url?(settings.config_value(:base_url)) && settings.config_value(:chat_model).present?
        end

        def native_json? = false

        private

        # Private and self-hosted hosts are allowed: only the platform owner
        # sets this URL.
        def http_url?(value)
          uri = URI.parse(value.to_s)
          uri.is_a?(URI::HTTP) && uri.host.present?
        rescue URI::InvalidURIError
          false
        end
      end

      register!

      private

      def llm_options = { provider: :openai, api_key: settings.api_key, api_base: settings.config_value(:base_url) }
    end
  end
end
