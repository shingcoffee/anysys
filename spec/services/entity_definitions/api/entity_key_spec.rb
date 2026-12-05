# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDefinitions::Api::EntityKey do
  describe ".for" do
    it "keys an existing entity by its id, written as an integer or digits" do
      expect(described_class.for(id: 12)).to eq("id:12")
      expect(described_class.for(id: "12")).to eq("id:12")
    end

    it "prefers a same-call ref over an id" do
      expect(described_class.for(id: 12, ref: " course ")).to eq("ref:course")
    end

    it "is nil for anything that is neither" do
      expect(described_class.for).to be_nil
      expect(described_class.for(id: "Course")).to be_nil
      expect(described_class.for(id: "", ref: "  ")).to be_nil
    end
  end

  it "reads the id and the ref back out of a key" do
    expect(described_class.id_of("id:12")).to eq(12)
    expect(described_class.id_of("ref:course")).to be_nil
    expect(described_class.ref_of("ref:course")).to eq("course")
    expect(described_class.ref_of("id:12")).to be_nil
  end
end
