# frozen_string_literal: true

require "rails_helper"

RSpec.describe Llm::BedrockBearer do
  let(:runtime) { "https://bedrock-runtime.us-west-2.amazonaws.com" }
  let(:credentials) { { provider: :bedrock, api_key: "ABSK-token", access_key_id: "", region: "us-west-2" } }
  let(:converse_body) do
    {
      output: { message: { role: "assistant", content: [ { text: "pong" } ] } },
      stopReason: "end_turn",
      usage: { inputTokens: 1, outputTokens: 1, totalTokens: 2 }
    }.to_json
  end

  def bearer_only?(request)
    request.headers["Authorization"] == "Bearer ABSK-token" &&
      request.headers.keys.none? { |name| name.downcase.start_with?("x-amz-") }
  end

  it "registers under the slug ruby_llm re-resolves chats by" do
    expect(RubyLLM::Provider.resolve(:bedrock_bearer)).to eq(described_class)
    expect(described_class.slug).to eq("bedrock_bearer")
  end

  it "authenticates a Converse completion with the bearer token instead of SigV4" do
    stub = stub_request(:post, "#{runtime}/model/amazon.nova-lite-v1:0/converse")
           .with { |request| bearer_only?(request) }
           .to_return(status: 200, body: converse_body, headers: { "Content-Type" => "application/json" })

    result = Llm.complete(**credentials, model: "amazon.nova-lite-v1:0", messages: [ { role: "user", content: "ping" } ])

    expect(result).to include(outcome: :success, text: "pong")
    expect(stub).to have_been_requested
  end

  it "authenticates a streamed Converse completion with the bearer token" do
    stub = stub_request(:post, "#{runtime}/model/amazon.nova-lite-v1:0/converse-stream")
           .with { |request| bearer_only?(request) }
           .to_return(status: 200, body: "", headers: { "Content-Type" => "application/vnd.amazon.eventstream" })

    Llm.complete(**credentials, model: "amazon.nova-lite-v1:0", messages: [ { role: "user", content: "ping" } ],
                                on_chunk: ->(_text) { })

    expect(stub).to have_been_requested
  end

  it "lists foundation models with the bearer token" do
    stub_request(:get, "https://bedrock.us-west-2.amazonaws.com/foundation-models")
      .with { |request| bearer_only?(request) }
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: {
        modelSummaries: [ { modelId: "amazon.nova-pro-v1:0", modelName: "Nova Pro" } ]
      }.to_json)

    expect(Llm.list_models(**credentials)).to eq(
      outcome: :success, models: [ { "id" => "amazon.nova-pro-v1:0", "display_name" => "Nova Pro" } ]
    )
  end

  it "maps a rejected bearer token to :configuration_error" do
    stub_request(:post, "#{runtime}/model/amazon.nova-lite-v1:0/converse")
      .to_return(status: 403, body: { message: "Invalid API Key format" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    result = Llm.complete(**credentials, model: "amazon.nova-lite-v1:0", messages: [ { role: "user", content: "ping" } ])

    expect(result[:outcome]).to eq(:configuration_error)
  end
end
