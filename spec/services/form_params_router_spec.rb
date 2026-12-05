# frozen_string_literal: true

require "rails_helper"

RSpec.describe FormParamsRouter do
  let_it_be(:customer) { create(:customer) }

  let(:entity) do
    create(:entity, customer: customer,
           property_schema: [
             { "name" => "Grade", "name_slug" => "grade", "type" => "String" }
           ].to_json)
  end

  let(:page) do
    config = {
      "pages" => [
        {
          "id" => "page_1",
          "name" => "Form",
          "fields" => [
            { "property_slug" => "grade", "source" => "entity", "source_section" => "Form" }
          ]
        }
      ],
      "metadata" => { "entity_id" => entity.id, "entity_name" => entity.name }
    }

    page = build(:page, customer: customer, entity: entity)
    page.configuration = config.to_json
    page.save!
    page
  end

  describe ".call" do
    context "with nested params" do
      let(:raw_params) do
        {
          "entity" => { "grade" => "A" }
        }
      end

      it "routes entity params to primary.entity" do
        result = described_class.call(page, raw_params)
        expect(result[:primary][:entity]).to eq("grade" => "A")
      end

      it "returns empty base_models" do
        result = described_class.call(page, raw_params)
        expect(result[:primary][:base_models]).to eq({})
      end

      it "returns empty associations when no assoc params" do
        result = described_class.call(page, raw_params)
        expect(result[:associations]).to eq([])
      end
    end

    context "with bridge entity association params" do
      let(:target_entity) do
        create(:entity, customer: customer, name: "Course", property_schema: [
          { "name" => "Credits", "name_slug" => "credits", "type" => "Integer" }
        ].to_json)
      end

      let(:bridge_entity) do
        create(:entity, customer: customer, name: "assoc_student_course", category: :bridge, property_schema: [
          { "name" => "Course", "name_slug" => "course", "type" => "EntityReference", "entity_id" => target_entity.id },
          { "name" => "Score", "name_slug" => "score", "type" => "String" }
        ].to_json)
      end

      let(:page_with_assoc) do
        # Add association to entity
        entity.associations_json = [
          {
            "target_entity_id" => target_entity.id,
            "target_entity_name" => target_entity.name,
            "bridge_entity_id" => bridge_entity.id,
            "bridge_entity_name" => bridge_entity.name,
            "association_type" => "has_many"
          }
        ]
        entity.save(validate: false)

        config = {
          "pages" => [
            {
              "id" => "page_1",
              "name" => "Student",
              "fields" => [
                { "property_slug" => "grade", "source" => "entity", "source_section" => "Student" }
              ]
            },
            {
              "id" => "page_2",
              "name" => "Course",
              "fields" => [
                { "property_slug" => "course", "source" => "bridge", "source_section" => bridge_entity.id.to_s },
                { "property_slug" => "score", "source" => "bridge", "source_section" => bridge_entity.id.to_s }
              ]
            }
          ],
          "metadata" => { "entity_id" => entity.id, "entity_name" => entity.name }
        }

        page = build(:page, customer: customer, entity: entity)
        page.configuration = config.to_json
        page.save!
        page
      end

      let(:raw_params) do
        {
          "entity" => { "grade" => "A" },
          "assoc" => {
            bridge_entity.id.to_s => { "course" => "12", "score" => "95" }
          }
        }
      end

      it "routes bridge params keyed by bridge entity id into bridge.params" do
        result = described_class.call(page_with_assoc, raw_params)
        assoc = result[:associations].first
        expect(assoc[:bridge][:params]).to eq("course" => "12", "score" => "95")
      end

      it "ignores a section keyed by the bridge entity name" do
        result = described_class.call(page_with_assoc, { "assoc" => { bridge_entity.name => { "course" => "12" } } })
        expect(result[:associations]).to eq([])
      end

      it "sets bridge entity metadata" do
        result = described_class.call(page_with_assoc, raw_params)
        assoc = result[:associations].first
        expect(assoc[:bridge][:entity_id]).to eq(bridge_entity.id)
        expect(assoc[:bridge][:entity_name]).to eq(bridge_entity.name)
      end

      it "sets target entity metadata" do
        result = described_class.call(page_with_assoc, raw_params)
        assoc = result[:associations].first
        expect(assoc[:entity_id]).to eq(target_entity.id)
        expect(assoc[:entity_name]).to eq(target_entity.name)
      end

      it "drops a section whose cached bridge id names another tenant's entity" do
        foreign = create(:entity, customer: create(:customer), name: "assoc_student_course", category: :bridge)
        page_with_assoc
        entity.associations_json = entity.associations_json.map { |assoc| assoc.merge("bridge_entity_id" => foreign.id) }
        entity.save(validate: false)

        result = described_class.call(page_with_assoc.reload, { "assoc" => { foreign.id.to_s => { "course" => "12" } } })
        expect(result[:associations]).to eq([])
      end
    end

    context "with empty params" do
      it "returns empty groups" do
        result = described_class.call(page, {})
        expect(result[:primary][:base_models]).to eq({})
        expect(result[:primary][:entity]).to eq({})
        expect(result[:associations]).to eq([])
      end
    end

    context "when assoc params key does not match any configured association" do
      it "ignores unrecognised assoc section keys and returns empty associations" do
        raw_params = {
          "entity" => { "grade" => "B" },
          "assoc" => { "unknown_section" => { "foo" => "bar" } }
        }
        result = described_class.call(page, raw_params)
        expect(result[:associations]).to eq([])
      end
    end

    context "with an association that has no bridge_entity_id" do
      let(:target_entity) do
        create(:entity, customer: customer, name: "Product", property_schema: [
          { "name" => "Title", "name_slug" => "title", "type" => "String" }
        ].to_json)
      end

      let(:page_with_name_only_assoc) do
        entity.associations_json = [
          {
            "target_entity_id" => target_entity.id,
            "target_entity_name" => target_entity.name,
            "bridge_entity_name" => "assoc_student_product",
            "association_type" => "has_many"
          }
        ]
        entity.save(validate: false)

        config = {
          "pages" => [
            {
              "id" => "page_1",
              "name" => "Student",
              "fields" => [
                { "property_slug" => "title", "source" => "bridge", "source_section" => "assoc_student_product" }
              ]
            }
          ],
          "metadata" => { "entity_id" => entity.id, "entity_name" => entity.name }
        }

        p = build(:page, customer: customer, entity: entity)
        p.configuration = config.to_json
        p.save!
        p
      end

      it "does not route a section matched only by the cached bridge name" do
        raw_params = {
          "entity" => { "grade" => "A" },
          "assoc" => { "assoc_student_product" => { "title" => "Widget" } }
        }
        expect(described_class.call(page_with_name_only_assoc, raw_params)[:associations]).to eq([])
      end
    end

    context "when assoc params value is not a hash" do
      it "skips non-hash section values" do
        raw_params = {
          "entity" => { "grade" => "A" },
          "assoc" => { "some_section" => "not_a_hash" }
        }
        result = described_class.call(page, raw_params)
        expect(result[:associations]).to eq([])
      end
    end
  end

  # -----------------------------------------------------------------------
  # Branch-coverage additions — remaining arms not reached above
  # -----------------------------------------------------------------------

  describe "association_meta — branch coverage for nil guards and fallbacks" do
    let(:target_entity) do
      create(:entity, customer: customer, name: "Widget", property_schema: [
        { "name" => "Title", "name_slug" => "title", "type" => "String" }
      ].to_json)
    end

    let(:bridge_entity) { create(:entity, customer: customer, name: "assoc_student_widget", category: :bridge) }

    def page_for_bridge(bridge_id)
      entity.associations_json = [{
        "target_entity_id"   => target_entity.id,
        "target_entity_name" => target_entity.name,
        "bridge_entity_id"   => bridge_id,
        "association_type"   => "has_many"
      }]
      entity.save(validate: false)

      config = {
        "pages" => [{
          "id" => "p1",
          "fields" => [{ "property_slug" => "title", "source" => "bridge", "source_section" => bridge_id.to_s }]
        }],
        "metadata" => { "entity_id" => entity.id, "entity_name" => entity.name }
      }
      p = build(:page, customer: customer, entity: entity)
      p.configuration = config.to_json
      p.save!
      p
    end

    it "uses assoc target_entity_name when the target Entity no longer exists" do
      page = page_for_bridge(bridge_entity.id)
      target_entity.destroy
      result = described_class.call(page, { "assoc" => { bridge_entity.id.to_s => { "title" => "Gadget" } } })
      assoc = result[:associations].first
      expect(assoc).not_to be_nil
      expect(assoc[:entity_name]).to eq("Widget")
    end

    it "skips a section whose bridge Entity no longer exists" do
      page = page_for_bridge(999_999)
      result = described_class.call(page, { "assoc" => { "999999" => { "title" => "Gadget" } } })
      expect(result[:associations]).to eq([])
    end

    it "returns empty associations when entity has no associations (entity&.associations_json || [] line 74)" do
      # Page entity has no associations → associations stays [] → sections loop has no matches
      result = described_class.call(page, { "assoc" => { "some_section" => { "x" => "1" } } })
      expect(result[:associations]).to eq([])
    end

    it "find_bound_entity returns nil when metadata has no entity_id (line 96 :else guard)" do
      # Build a page with config.metadata that omits entity_id entirely.
      config = { "pages" => [{ "id" => "p1", "fields" => [
        { "property_slug" => "x", "source" => "bridge", "source_section" => "s1" }
      ] }], "metadata" => {} }
      p = build(:page, customer: customer)
      p.configuration = config.to_json
      p.save!(validate: false)
      result = described_class.call(p, { "assoc" => { "s1" => { "x" => "1" } } })
      expect(result[:associations]).to eq([])
    end

    it "returns no association for a blank section key" do
      entity.associations_json = [{
        "target_entity_id"   => target_entity.id,
        "target_entity_name" => target_entity.name,
        "bridge_entity_id"   => 999_999,   # non-existent → find_by returns nil → &.name is nil
        "bridge_entity_name" => "assoc_x",
        "association_type"   => "has_many"
      }]
      entity.save(validate: false)

      config = {
        "pages" => [{
          "id" => "p1",
          "fields" => [{ "property_slug" => "t", "source" => "bridge", "source_section" => nil.to_s }]
        }],
        "metadata" => { "entity_id" => entity.id }
      }
      p = build(:page, customer: customer, entity: entity)
      p.configuration = config.to_json
      p.save!
      # section_name won't match nil-named bridge → no association returned (graceful)
      result = described_class.call(p, { "assoc" => { "" => { "t" => "v" } } })
      expect(result[:associations]).to eq([])
    end
  end
end
