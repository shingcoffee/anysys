# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AiAssistant::Subsystems::Flows schema" do
  [false, true].each do |admin_only|
    context(admin_only ? "for admin-only builds" : "for every other build") do
      let(:schema) { AiAssistant::Subsystems::Flows.schema(admin_only: admin_only) }

      it "documents every schema node the model reads" do
        expect(Operations::SchemaLint.document_problems(schema)).to eq([])
      end

      it "accepts every example" do
        Array(schema["examples"]).each do |example|
          expect(AiAssistant::Subsystems::Flows.schema_errors(example, admin_only: admin_only)).to eq([])
        end
      end
    end
  end

  describe "for admin-only builds" do
    it "allows only staff journeys whose steps just save their record" do
      errors = AiAssistant::Subsystems::Flows.schema_errors(AiAssistant::Subsystems::Flows.schema["examples"].first, admin_only: true)

      expect(errors).to include(a_string_starting_with("/journeys/0/audience:"), a_string_starting_with("/journeys/0/continues_to:"),
                                a_string_starting_with("/journeys/1/steps/0/processing:"), a_string_starting_with("/journeys/3/steps/0/paid_status:"))
    end

    it "leaves the schema of every other build as it is" do
      AiAssistant::Subsystems::Flows.schema(admin_only: true)

      expect(AiAssistant::Subsystems::Flows.schema.dig("$defs", "audience", "enum")).to eq(%w[admin member public])
      expect(AiAssistant::Subsystems::Flows.schema.dig("$defs", "flowStep", "properties")).to include("processing", "paid_status")
    end
  end
end
