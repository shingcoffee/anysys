# frozen_string_literal: true

module AiAssistant
  module Providers
    # Generation through Llm (ruby_llm), shared by every vendor ruby_llm can
    # reach. The including vendor declares:
    #
    #   - #llm_options (private) — the ruby_llm provider and its credentials:
    #     { provider:, api_key:, api_base:, organization:, access_key_id:, region: }
    #   - `default_chat_model` — used when the row names no chat model
    #   - `native_json?` — false when the endpoint has no `response_format`
    #     JSON mode; the JSON contract then travels in the prompt
    #   - `max_output_tokens(model)` — for an API that caps replies low by default
    module LlmChat
      extend ActiveSupport::Concern

      # Replies are whole JSON documents. A sub-system build writes them
      # without streaming, and a slower model can take minutes on its flows
      # or processing; a short read timeout would cut them off and retry.
      REQUEST_TIMEOUT = 300
      HEALTH_TIMEOUT = 30

      class_methods do
        def supports_generation?   = true
        def supports_native_tools? = true
        def supports_streaming?    = true
        def native_json?           = true
        def default_chat_model     = nil
        def max_output_tokens(_model) = nil
      end

      # A one-word completion proves the key and the chat model.
      def health_check
        return unavailable unless self.class.configured?(settings)

        result = Llm.complete(**llm_options, model: configured_model, messages: [{ role: "user", content: "ping" }],
                                             request_timeout: HEALTH_TIMEOUT)
        return result unless %i[success empty].include?(result[:outcome])

        outcome_hash(:success, result[:raw], models: listed_models)
      end

      private

      # Best effort: not every endpoint lists its models.
      def listed_models = Llm.list_models(**llm_options, request_timeout: HEALTH_TIMEOUT)[:models]

      def complete(messages:, tools: nil, json: nil, model: nil, temperature: nil, max_tokens: nil,
                   timeout: REQUEST_TIMEOUT, on_chunk: nil, before_request: nil, before_tool_call: nil)
        tools = Array(tools).compact
        json = tools.empty? if json.nil?
        model = model.presence || configured_model
        Llm.complete(
          **llm_options,
          model: model,
          messages: prepared(messages, json: json),
          json: json && self.class.native_json?,
          tools: tools.presence,
          temperature: temperature,
          max_tokens: max_tokens || self.class.max_output_tokens(model),
          request_timeout: timeout,
          on_chunk: on_chunk, before_request: before_request, before_tool_call: before_tool_call
        )
      end

      def configured_model = chat_model(self.class.default_chat_model)

      def prepared(messages, json:)
        messages = Array(messages)
        messages = messages.map { |message| message.except(:images, "images") } unless self.class.supports_images?
        return messages unless json && !self.class.native_json?

        messages + [{ role: "system", content: Base::JSON_REPLY_FORMAT }]
      end
    end
  end
end
