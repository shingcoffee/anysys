# frozen_string_literal: true

require "rails_helper"

RSpec.describe Entities::BridgeParticipantSlugs do
  it "slugs the source and target names" do
    expect(described_class.for("Student Profile", "Course")).to eq(%w[student_profile course])
  end

  it "suffixes the target when both participants slug the same" do
    expect(described_class.for("Person", "Person")).to eq(%w[person person_2])
    expect(described_class.for("Person", "person")).to eq(%w[person person_2])
  end

  it "keeps the reserved-slug rename before comparing" do
    expect(described_class.for("Customer", "Customer")).to eq(%w[customer_ref customer_ref_2])
  end

  it "renames a participant named like a method its records answer to" do
    expect(described_class.for("Student", "Class")).to eq(%w[student class_ref])
  end
end
