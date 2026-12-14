# frozen_string_literal: true

# AiAssistant::Providers (registry) is referenced by `register!` at
# class-body load time. Force-load it so this file is safe to require in
# isolation (eager load may hit this file before providers.rb).
require_relative "../providers"

module AiAssistant
  module Providers
    # DeepSeek chat via Llm / RubyLLM :deepseek. Generation only.
    class Deepseek < Base
      include LlmChat

      DEFAULT_CHAT_MODEL = "deepseek-chat"

      class << self
        def key                  = "deepseek"
        def default_display_name = "DeepSeek"

        def config_fields
          [
            { name: :chat_model, label: "Chat model", type: :string, default: DEFAULT_CHAT_MODEL }
          ]
        end

        def configured?(settings)
          settings.api_key.present?
        end

        def supports_images?   = false
        def default_chat_model = DEFAULT_CHAT_MODEL
      end

      register!

      private

      def llm_options = { provider: :deepseek, api_key: settings.api_key }
    end
  end
end
