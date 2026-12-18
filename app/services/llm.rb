# frozen_string_literal: true

require "ruby_llm"

# Llm
#
# Single app-level entry point for chat completions and model listing, backed
# by the ruby_llm gem (per AGENTS.md: prefer a mature library, wrap it behind
# one thin service). Any ruby_llm provider works; `api_base` points one at an
# OpenAI-compatible or self-hosted endpoint.
#
# Callers never construct RubyLLM::Chat. Credentials are per call via
# RubyLLM.context.
class Llm
  DEFAULT_TIMEOUT = 60
  MAX_TOOL_CALLS = 8
  MAX_COMPLETIONS = MAX_TOOL_CALLS + 1
  KEYLESS_PROVIDERS = %i[ollama gpustack].freeze

  class ToolLimitExceeded < StandardError; end
  class CallBudgetExceeded < StandardError; end

  # RubyLLM 1.16's before_message callback is AFTER the HTTP call for
  # non-streaming completions and also fires for tool-result messages. Its
  # provider_completion seam is the actual request boundary, including native
  # tool recursion. Prepend on this chat instance only, never globally.
  module CompletionBoundary
    private

    def provider_completion(&block)
      @anysys_before_request.call
      super(&block)
    end
  end

  CONFIGURATION_ERRORS = [
    RubyLLM::BadRequestError,
    RubyLLM::UnauthorizedError,
    RubyLLM::PaymentRequiredError,
    RubyLLM::ForbiddenError,
    RubyLLM::ContextLengthExceededError,
    RubyLLM::ConfigurationError,
    RubyLLM::ModelNotFoundError,
    RubyLLM::InvalidRoleError,
    RubyLLM::UnsupportedAttachmentError
  ].freeze

  def self.complete(**kwargs)
    new(**kwargs).complete
  end

  # The models the endpoint lists, as [{ "id", "display_name" }] sorted by id.
  def self.list_models(**credentials)
    new(model: nil, messages: [], **credentials).list_models
  end

  # The most tokens +model+ may write in one reply, from ruby_llm's model
  # registry; nil when the registry doesn't know the model.
  def self.max_output_tokens(provider:, model:)
    RubyLLM.models.find(model.to_s, provider.to_s).max_tokens
  rescue RubyLLM::ModelNotFoundError
    nil
  end

  # @param api_key [String] for Bedrock, the secret access key paired with
  #   `access_key_id`, or a Bedrock API key (AWS_BEARER_TOKEN_BEDROCK) when
  #   `access_key_id` is blank.
  # @param json [Boolean] asks for the API's JSON object mode. Only pass it to
  #   an endpoint that supports `response_format`; it is ignored with tools.
  # @param on_chunk [#call, nil] receives each token as it arrives. Supplying
  #   it switches the request to server-sent streaming; the return value is
  #   unchanged either way, so a caller that cannot use partial text simply
  #   omits it.
  def initialize(provider:, model:, messages:, api_key: nil, api_base: nil, organization: nil,
                 access_key_id: nil, region: nil, json: false, tools: nil, temperature: nil,
                 max_tokens: nil, request_timeout: DEFAULT_TIMEOUT, on_chunk: nil,
                 before_request: nil, before_tool_call: nil, call_budget: MAX_COMPLETIONS)
    @provider = provider.to_sym
    @model = model
    @messages = Array(messages)
    @api_key = api_key.to_s
    @api_base = api_base.presence
    @organization = organization.presence
    @access_key_id = access_key_id.to_s
    @region = region.to_s
    @json = json
    @tools = Array(tools).compact
    @temperature = temperature
    @max_tokens = max_tokens
    @request_timeout = request_timeout
    @on_chunk = on_chunk
    @before_request = before_request
    @before_tool_call = before_tool_call
    @call_budget = call_budget
    @calls = 0
  end

  def complete
    error = configuration_problem
    return failure(:configuration_error, error) if error

    message = run_chat
    text = extract_text(message)
    if text.blank?
      { outcome: :empty, text: nil, raw: raw_of(message) }
    else
      { outcome: :success, text: text, raw: raw_of(message) }
    end
  rescue *CONFIGURATION_ERRORS => e
    failure(:configuration_error, e.message)
  rescue ToolLimitExceeded => e
    failure(:unreachable, e.message)
  rescue CallBudgetExceeded => e
    failure(:budget_exceeded, e.message)
  rescue RubyLLM::Error, Faraday::Error => e
    failure(:unreachable, e.message)
  end

  def list_models
    error = configuration_problem
    return failure(:configuration_error, error) if error

    models = provider_class.new(context_config).list_models
                           .map { |info| { "id" => info.id.to_s, "display_name" => (info.name.presence || info.id).to_s } }
    { outcome: :success, models: models.uniq { |model| model["id"] }.sort_by { |model| model["id"] } }
  rescue *CONFIGURATION_ERRORS => e
    failure(:configuration_error, e.message)
  rescue RubyLLM::Error, Faraday::Error => e
    failure(:unreachable, e.message)
  end

  private

  def configuration_problem
    return "unsupported provider" unless provider_class
    return "missing region" if @provider == :bedrock && @region.blank?

    "missing api_key" if @api_key.blank? && KEYLESS_PROVIDERS.exclude?(@provider)
  end

  def provider_class = RubyLLM::Provider.resolve(ruby_llm_provider)

  def ruby_llm_provider = bedrock_bearer? ? BedrockBearer::SLUG.to_sym : @provider

  def bedrock_bearer? = @provider == :bedrock && @access_key_id.blank?

  def context_config = RubyLLM.context { |config| apply_provider_config(config) }.config

  def run_chat
    ctx = RubyLLM.context { |config| apply_provider_config(config) }
    chat = ctx.chat(model: @model, provider: ruby_llm_provider, assume_model_exists: true)
    seed(chat)
    apply_options(chat)
    chat.instance_variable_set(:@anysys_before_request, method(:reserve_request!))
    chat.singleton_class.prepend(CompletionBoundary)
    cap_tool_calls(chat)
    return chat.complete unless @on_chunk

    chat.complete { |chunk| emit(chunk) }
  end

  # Tool-call and usage frames arrive on the same stream with no content, and a
  # subscriber that raises must not take the whole completion down with it.
  def emit(chunk)
    content = chunk.respond_to?(:content) ? chunk.content : chunk
    return if content.nil?

    text = content.to_s
    @on_chunk.call(text) unless text.empty?
  rescue StandardError => e
    Rails.logger.error("[llm] stream subscriber failed: #{e.class}: #{e.message}")
  end

  # Every ruby_llm provider but Bedrock names its options `<provider>_api_key`
  # and `<provider>_api_base`.
  def apply_provider_config(config)
    config.request_timeout = @request_timeout
    if bedrock_bearer?
      config.bedrock_bearer_token = @api_key
      config.bedrock_region = @region
    elsif @provider == :bedrock
      config.bedrock_api_key = @access_key_id
      config.bedrock_secret_key = @api_key
      config.bedrock_region = @region
    else
      config.public_send(:"#{@provider}_api_key=", @api_key) if @api_key.present?
      config.public_send(:"#{@provider}_api_base=", @api_base) if @api_base
    end
    config.openai_organization_id = @organization if @organization && @provider == :openai
  end

  def seed(chat)
    system_parts = []
    @messages.each do |msg|
      role = (msg[:role] || msg["role"]).to_s
      content = message_content(msg)
      if role == "system"
        system_parts << content.to_s
      else
        chat.add_message(role: role.to_sym, content: content)
      end
    end
    chat.with_instructions(system_parts.join("\n\n")) if system_parts.any?
  end

  def message_content(msg)
    text = (msg[:content] || msg["content"]).to_s
    images = Array(msg[:images] || msg["images"]).compact
    return text if images.empty?

    RubyLLM::Content.new(text, images)
  end

  def apply_options(chat)
    params = {}
    params[:response_format] = { type: "json_object" } if @json && @tools.empty?
    params.merge!(reply_limit) if @max_tokens
    chat.with_params(**params) if params.any?
    chat.with_temperature(@temperature) unless @temperature.nil?
    chat.with_tools(*@tools) if @tools.any?
  end

  # Bedrock Converse reads the limit from inferenceConfig and silently
  # ignores a top-level max_tokens.
  def reply_limit
    @provider == :bedrock ? { inferenceConfig: { maxTokens: @max_tokens } } : { max_tokens: @max_tokens }
  end

  def cap_tool_calls(chat)
    return if @tools.empty?

    count = 0
    chat.before_tool_call do
      @before_tool_call&.call
      count += 1
      raise ToolLimitExceeded, "tool call cap #{MAX_TOOL_CALLS}" if count > MAX_TOOL_CALLS
    end
  end

  def reserve_request!
    raise CallBudgetExceeded, "vendor_call_budget" if @calls >= @call_budget

    @before_request&.call
    @calls += 1
  end

  def extract_text(message)
    return "" unless message

    content = message.respond_to?(:content) ? message.content : message
    case content
    when Hash then content.to_json
    else content.to_s.strip
    end
  end

  def raw_of(message)
    message.respond_to?(:raw) ? message.raw : nil
  end

  def failure(outcome, error)
    { outcome: outcome, text: nil, raw: { "error" => error } }
  end
end
