# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDefinitions::ChoiceList do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:course) { create(:entity, customer: customer, name: "Course") }
  let(:names) { described_class.names_by_id(customer.id) }

  describe ".names_by_id" do
    it "maps the tenant's entities and nobody else's" do
      foreign = create(:entity, customer: create(:customer), name: "Foreign")

      expect(names[course.id]).to eq("Course")
      expect(names).not_to have_key(foreign.id)
    end
  end

  describe ".to_prompt" do
    it "keeps a stored entity id that still names an entity" do
      config = described_class.to_prompt(
        { "options_source" => "entity_entries", "entity_id" => course.id.to_s },
        names_by_id: names
      )

      expect(config).to eq("options_source" => "entity_entries", "entity_id" => course.id.to_s)
    end

    it "drops an id with no entity behind it rather than echoing the number" do
      config = described_class.to_prompt(
        { "options_source" => "entity_entries", "entity_id" => "999999" },
        names_by_id: names
      )

      expect(config).to eq("options_source" => "entity_entries")
    end

    it "leaves a self-contained list alone" do
      config = { "options" => [{ "value" => "low", "label" => "Low" }] }

      expect(described_class.to_prompt(config, names_by_id: names)).to eq(config)
    end
  end

  describe ".bound?" do
    it "is true for a binding by id or by ref, and false for a static list" do
      expect(described_class.bound?("entity_id" => course.id.to_s)).to be true
      expect(described_class.bound?("options_entity_ref" => "course")).to be true
      expect(described_class.bound?("options" => %w[Low High])).to be false
      expect(described_class.bound?(nil)).to be false
    end
  end

  describe ".source_of" do
    def bound_to(id, **extra)
      described_class.source_of({ "options_source" => "entity_entries", "entity_id" => id, **extra })
    end

    it "is nil for a list that carries its own options" do
      expect(described_class.source_of({ "options" => %w[Low High] })).to be_nil
      expect(described_class.source_of(nil)).to be_nil
    end

    it "compares equal however the id was typed" do
      expect(bound_to(course.id)).to eq(bound_to(course.id.to_s))
      expect(bound_to(course.id).entity_id).to eq(course.id.to_s)
    end

    it "ignores the label, which only changes what is displayed" do
      expect(bound_to(course.id, "label_field" => "title")).to eq(bound_to(course.id))
    end

    it "distinguishes a different entity, even one with the same name" do
      twin = create(:entity, customer: customer, name: "Course")

      expect(bound_to(course.id)).not_to eq(bound_to(twin.id))
    end

    it "reads a pending ref as its own source" do
      expect(described_class.source_of({ "options_entity_ref" => "course" }).entity_ref).to eq("course")
    end

    it "has no value field: the stored value is always the record id" do
      expect(EntityDefinitions::ChoiceList::Source.members).to eq(%i[options_source entity_id entity_ref])
    end
  end
end
