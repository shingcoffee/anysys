# frozen_string_literal: true

# AiAssistant::Providers (registry) is referenced by `register!` at
# class-body load time. Force-load it so this file is safe to require in
# isolation (eager load may hit this file before providers.rb).
require_relative "../providers"

module AiAssistant
  module Providers
    # Qwen through DashScope's OpenAI-compatible endpoint, via Llm / RubyLLM
    # :openai. Generation only.
    class Qwen < Base
      include LlmChat

      DEFAULT_CHAT_MODEL = "qwen-plus"
      API_BASE = "https://dashscope.aliyuncs.com/compatible-mode/v1"

      class << self
        def key                  = "qwen"
        def default_display_name = "Qwen"

        def config_fields
          [
            { name: :chat_model, label: "Chat model", type: :string, default: DEFAULT_CHAT_MODEL }
          ]
        end

        def configured?(settings)
          settings.api_key.present?
        end

        def default_chat_model = DEFAULT_CHAT_MODEL
      end

      register!

      private

      def llm_options = { provider: :openai, api_key: settings.api_key, api_base: API_BASE }
    end
  end
end
