# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AiAssistant::Subsystems::Flows schema" do
  it "documents every schema node the model reads" do
    expect(Operations::SchemaLint.document_problems(AiAssistant::Subsystems::Flows.schema)).to eq([])
  end

  it "accepts every example" do
    Array(AiAssistant::Subsystems::Flows.schema["examples"]).each do |example|
      expect(AiAssistant::Subsystems::Flows.schema_errors(example)).to eq([])
    end
  end
end
