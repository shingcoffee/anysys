# frozen_string_literal: true

require "ruby_llm"

class Llm
  # Bedrock Converse authenticated with a Bedrock API key — the bearer token
  # AWS hands out as AWS_BEARER_TOKEN_BEDROCK — instead of SigV4 access keys.
  # Hand-rolled because ruby_llm (through 2.2) only signs Bedrock with SigV4;
  # it reuses the stock provider and swaps only the per-request signature, so
  # chat, tools, streaming and model listing stay ruby_llm's.
  class BedrockBearer < RubyLLM::Providers::Bedrock
    SLUG = "bedrock_bearer"

    class << self
      # ruby_llm re-resolves a chat's provider by slug, so it must match the
      # registered name.
      def slug = SLUG
      def configuration_options = super + %i[bedrock_bearer_token]
      def configuration_requirements = %i[bedrock_bearer_token bedrock_region]
    end

    RubyLLM::Provider.register(SLUG, self)

    private

    def sign_headers(*, **)
      { "Authorization" => "Bearer #{@config.bedrock_bearer_token}", "Content-Type" => "application/json" }
    end
  end
end
