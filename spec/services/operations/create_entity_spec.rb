# frozen_string_literal: true

require "rails_helper"

RSpec.describe Operations::CreateEntity do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other) { create(:customer) }
  let_it_be(:admin) { create(:user, :admin, customer: customer) }
  let_it_be(:member) { create(:user, :member, customer: customer) }
  let_it_be(:foreign_admin) { create(:user, :admin, customer: other) }
  let_it_be(:domain) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:context) { Operations::Context.new(customer: customer, actor: admin, channel: "assistant") }
  let(:mapper) { EntityDefinitions::Api::Mapper.new(customer: customer) }
  let!(:constant) { create(:constant, :with_status, :customer_specific, customer: customer) }

  def run(input, ctx: context)
    Operations::Activities::Execute.call(operation: "create_entity", input: input, context: ctx)
  end

  def domain_of(entity)
    EntityDomainMembership.for_customer(customer.id).find_by(entity_id: entity.id)&.entity_domain_id
  end

  def full_payload
    {
      "domain" => domain.name,
      "entities" => [
        {
          "ref" => "course",
          "name" => "Course",
          "attribute_groups" => [{ "key" => "basics", "name" => "Basics", "icon" => "folder", "color" => "indigo" }],
          "attributes" => [
            { "name" => "Title", "group" => "basics", "rules" => [{ "type" => "presence" }] },
            {
              "name" => "Level",
              "html_type" => "select",
              "group" => "basics",
              "options" => { "source" => "static", "values" => %w[Beginner Advanced] }
            },
            {
              "name" => "Enrollment count",
              "kind" => "computed",
              "aggregate" => { "related_entity_ref" => "student", "function" => "count", "direction" => "target" }
            }
          ]
        },
        {
          "ref" => "student",
          "name" => "Student",
          "display_label" => "Learner",
          "description" => "Enrolled people",
          "settings" => { "icon" => "custom", "color" => "#0f766e", "default_values" => { "email" => "a@b.c" } },
          "attribute_groups" => [{ "key" => "contact", "name" => "Contact", "icon" => "mail", "color" => "sky" }],
          "attributes" => [
            {
              "name" => "Email",
              "html_type" => "email",
              "group" => "contact",
              "rules" => [{ "type" => "presence" }, { "type" => "format_email" }],
              "access" => { "visible_to" => { "admin" => true, "member" => true, "public" => false } }
            },
            {
              "name" => "Status",
              "html_type" => "select",
              "group" => "contact",
              "options" => { "source" => "constant", "constant_id" => constant.id }
            },
            {
              "name" => "Favorite course",
              "html_type" => "select",
              "options" => { "source" => "entity_entries", "entity_ref" => "course", "label_field" => "title" }
            },
            { "name" => "Resume", "html_type" => "file", "file" => { "accept" => ".pdf", "multiple" => false } },
            { "name" => "Hours", "html_type" => "number" },
            { "name" => "Rate", "html_type" => "number" },
            { "name" => "Total", "kind" => "calculated", "html_type" => "number", "formula" => "hours * rate" },
            { "name" => "Course count", "kind" => "computed", "aggregate" => { "related_entity_ref" => "course", "function" => "count", "direction" => "source" } },
            {
              "name" => "Average score",
              "kind" => "computed",
              "aggregate" => {
                "related_entity_ref" => "course",
                "function" => "avg",
                "source_attribute" => "score",
                "precision" => 1,
                "direction" => "source"
              }
            }
          ],
          "associations" => [{
            "related_entity_ref" => "course",
            "display_field" => "title",
            "bridge_attributes" => [
              { "name" => "Enrolled On", "html_type" => "date" },
              { "name" => "Score", "html_type" => "number" }
            ]
          }]
        }
      ]
    }
  end

  it "creates a related set covering every attribute kind and returns slugs, versions, and bridges" do
    outcome = run(full_payload)

    expect(outcome.status).to eq("succeeded"), Array(outcome.violations).map(&:as_json).inspect
    student = Entity.find_by!(customer_id: customer.id, name: "Student")
    course = Entity.find_by!(customer_id: customer.id, name: "Course")
    expect(outcome.data["created"].map { |row| row.slice("id", "name", "ref") }).to eq([
      { "id" => course.id, "name" => "Course", "ref" => "course" },
      { "id" => student.id, "name" => "Student", "ref" => "student" }
    ])
    expect(outcome.data["domain"]).to eq(domain.name)
    expect(outcome.data["bridges"]).to include("assoc_student_course")
    expect(outcome.effects).to include(hash_including("kind" => "entity", "action" => "created", "id" => student.id, "name" => "Student"))

    row = outcome.data["created"].find { |item| item["name"] == "Student" }
    expect(row).not_to have_key("slug")
    expect(row["version"]).to eq(student.display_current_version.version_number)
    expect(row["attributes"].map { |attr| attr["slug"] }).to include("email", "total", "course_count")

    by_slug = student.property_schema_json.index_by { |attr| attr["name_slug"] }
    expect(by_slug["email"]["html_type"]).to eq("email")
    expect(by_slug["email"]["visibility"]).to include("public" => false)
    expect(by_slug["status"]["config"]).to include("source" => "constant", "constant_id" => constant.id)
    expect(by_slug["favorite_course"]["config"]).to eq("options_source" => "entity_entries", "entity_id" => course.id.to_s, "label_field" => "title")
    expect(by_slug["resume"]["config"]).to eq("accept" => ".pdf", "multiple" => false)
    expect(by_slug["total"]).to include("type" => "Calculated", "formula" => "hours * rate")
    expect(by_slug["course_count"]["type"]).to eq(Entity::COMPUTED_TYPE)
    expect(by_slug["course_count"]["config"]).to include("bridge_role" => "source")

    email_public = {
      "name" => "Email",
      "html_type" => "email",
      "group" => "contact",
      "rules" => [{ "type" => "presence" }, { "type" => "format_email" }],
      "access" => { "visible_to" => { "admin" => true, "member" => true, "public" => false } }
    }
    expect(by_slug["email"]).to include(mapper.attribute_to_stored(email_public).except("display_label", "name_slug"))

    expect(course.computed_fields.first.dig("config", "bridge_role")).to eq("target")

    bridge = Entity.find_by!(customer_id: customer.id, name: "assoc_student_course")
    expect(domain_of(student)).to eq(domain.id)
    expect(domain_of(course)).to eq(domain.id)
    expect(domain_of(bridge)).to eq(domain.id)
  end

  it "creates a person entity and an entity whose owner reference targets it in one call" do
    person_model = EntityDefinitions::Capabilities::PERSON_MODEL
    enable_module!("authentication", customer, name: "Authentication").set_extendable_model!(person_model, true)

    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "learner", "name" => "Learner", "extends" => person_model,
          "attributes" => [{ "name" => "Learner ID", "slug" => "learner_id", "html_type" => "text" }] },
        { "name" => "Assignment",
          "attributes" => [
            { "name" => "Title", "slug" => "title" },
            { "name" => "Learner", "slug" => "learner", "html_type" => "select", "owner" => true,
              "options" => { "source" => "entity_entries", "entity_ref" => "learner", "label_field" => "learner_id" } }
          ] }
      ]
    })

    expect(outcome.status).to eq("succeeded")
    assignment = Entity.find_by!(customer_id: customer.id, name: "Assignment")
    expect(People::Ownership.owner_reference(assignment)).to have_attributes(slug: "learner")
  end

  it "slugs a Model attribute and a Class participant so their records save" do
    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "class", "name" => "Class", "attributes" => [{ "name" => "Title" }] },
        { "name" => "Vehicle", "associations" => [{ "related_entity_ref" => "class", "display_field" => "title" }],
          "attributes" => [{ "name" => "Model" }] }
      ]
    })

    expect(outcome.status).to eq("succeeded"), Array(outcome.violations).map(&:as_json).inspect
    vehicle_type = Entity.find_by!(customer_id: customer.id, name: "Vehicle")
    class_type = Entity.find_by!(customer_id: customer.id, name: "Class")
    bridge = Entity.find_by!(customer_id: customer.id, name: "assoc_vehicle_class")
    expect(vehicle_type.property_schema_json.map { |attr| attr["name_slug"] }).to eq(["model_ref"])
    expect(bridge.property_schema_json.map { |attr| attr["name_slug"] }).to include("vehicle", "class_ref")

    save = lambda do |entity, values|
      contract = EntityEntryContract.build_for(entity, audience: "admin").new(EntityEntry.build_for(entity).new(customer_id: customer.id))
      contract.validate(values)
      Entries::Save.call(contract: contract, audience: "admin")
    end
    vehicle = save.call(vehicle_type, "model_ref" => "Civic")
    lesson = save.call(class_type, "title" => "Theory")
    link = save.call(bridge, "vehicle" => vehicle.entry.id.to_s, "class_ref" => lesson.entry.id.to_s)

    expect([vehicle, lesson, link]).to all(be_ok)
    expect(vehicle.entry.reload.data_json).to eq("model_ref" => "Civic")
    expect(link.entry.reload.data_json).to include("class_ref" => lesson.entry.id.to_s)
  end

  it "forbids a member and an admin of another customer and does not write" do
    [member, foreign_admin].each do |actor|
      ctx = Operations::Context.new(customer: customer, actor: actor, channel: "assistant")
      expect(run({ "domain" => domain.name, "entities" => [{ "name" => "X" }] }, ctx: ctx).status).to eq("forbidden")
    end

    expect(Entity.find_by(customer_id: customer.id, name: "X")).to be_nil
  end

  it "always creates, so two entities may share a name within one call and across calls" do
    existing = create(:entity, customer: customer, name: "Course", description: "Original")

    first = run({ "domain" => domain.name, "entities" => [{ "name" => "Course" }, { "name" => "Course" }] })
    second = run({ "domain" => domain.name, "entities" => [{ "name" => "Course", "description" => "Again" }] })

    expect([first.status, second.status]).to eq(%w[succeeded succeeded])
    ids = (first.data["created"] + second.data["created"]).map { |row| row["id"] }
    expect(ids.uniq.size).to eq(3)
    expect(ids).not_to include(existing.id)
    expect(Entity.where(customer_id: customer.id, name: "Course").count).to eq(4)
    expect(existing.reload.description).to eq("Original")
  end

  it "links each same-named entity in a call to the one its ref names" do
    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "course_a", "name" => "Course", "attributes" => [{ "name" => "Title" }] },
        { "ref" => "course_b", "name" => "Course", "attributes" => [{ "name" => "Code" }] },
        { "name" => "Student", "associations" => [{ "related_entity_ref" => "course_b", "display_field" => "code" }],
          "attributes" => [{ "name" => "Pick", "html_type" => "select",
                             "options" => { "source" => "entity_entries", "entity_ref" => "course_a", "label_field" => "title" } }] }
      ]
    })

    expect(outcome.status).to eq("succeeded"), Array(outcome.violations).map(&:as_json).inspect
    course_a, course_b, student_id = outcome.data["created"].map { |row| row["id"] }
    student = Entity.find(student_id)
    expect(student.associations_list.map { |assoc| assoc["target_entity_id"].to_i }).to eq([course_b])
    expect(student.property_schema_json.find { |attr| attr["name_slug"] == "pick" }["config"]).to include("entity_id" => course_a.to_s)
  end

  it "references existing entities and constants by id" do
    course = create(:entity, customer: customer, name: "Course",
                    property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
    create(:entity, customer: customer, name: "Course")

    outcome = run({
      "domain" => domain.name,
      "entities" => [{
        "name" => "Student",
        "attributes" => [
          { "name" => "Status", "html_type" => "select", "options" => { "source" => "constant", "constant_id" => constant.id } },
          { "name" => "Pick", "html_type" => "select",
            "options" => { "source" => "entity_entries", "entity_id" => course.id, "label_field" => "title" } },
          { "name" => "Course count", "kind" => "computed", "aggregate" => { "related_entity_id" => course.id, "function" => "count" } }
        ],
        "associations" => [{ "related_entity_id" => course.id, "display_field" => "title" }]
      }]
    })

    expect(outcome.status).to eq("succeeded"), Array(outcome.violations).map(&:as_json).inspect
    student = Entity.find(outcome.data["created"].first["id"])
    by_slug = student.property_schema_json.index_by { |attr| attr["name_slug"] }
    expect(student.associations_list.map { |assoc| assoc["target_entity_id"].to_i }).to eq([course.id])
    expect(by_slug["status"]["config"]).to include("constant_id" => constant.id)
    expect(by_slug["pick"]["config"]).to include("entity_id" => course.id.to_s)
    expect(EntityDefinitions::Api::Mapper.new(customer: customer).from_entity(student)["associations"].first)
      .to include("related_entity_id" => course.id, "related_entity_name" => "Course")
  end

  it "rejects a repeated ref, an unknown ref, and another tenant's ids without writing" do
    foreign = create(:entity, customer: other, name: "Course")
    foreign_constant = create(:constant, :with_status, :customer_specific, customer: other)

    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "course", "name" => "Course" },
        { "ref" => "course", "name" => "Program" },
        { "name" => "Student",
          "attributes" => [{ "name" => "Status", "html_type" => "select",
                             "options" => { "source" => "constant", "constant_id" => foreign_constant.id } }],
          "associations" => [{ "related_entity_ref" => "ghost", "display_field" => "title" },
                             { "related_entity_id" => foreign.id, "display_field" => "title" }] }
      ]
    })

    expect(outcome.status).to eq("invalid")
    expect(outcome.violations.map { |row| [row.code, row.pointer] }).to include(
      ["entity.duplicate_ref", "/entities/1/ref"],
      ["entity.ref_not_found", "/entities/2/associations/0/related_entity_ref"],
      ["entity.id_not_found", "/entities/2/associations/1/related_entity_id"],
      ["options.constant_id_not_found", "/entities/2/attributes/0/options/constant_id"]
    )
    expect(outcome.violations.map(&:message)).to all(be_present)
    expect(Entity.where(customer_id: customer.id)).to be_empty
  end

  it "requires exactly one of the id or the ref on every entity reference" do
    neither = { "display_field" => "title" }
    both = { "related_entity_id" => 1, "related_entity_ref" => "course", "display_field" => "title" }
    pick = { "name" => "Pick", "html_type" => "select", "options" => { "source" => "entity_entries", "label_field" => "title" } }
    count = { "name" => "Count", "kind" => "computed", "aggregate" => { "function" => "count" } }

    [
      [{ "associations" => [neither] }, ["schema.required", "/entities/1/associations/0/related_entity_ref"]],
      [{ "associations" => [both] }, ["schema.invalid", "/entities/1/associations/0"]],
      [{ "attributes" => [pick] }, ["schema.required", "/entities/1/attributes/0/options/entity_ref"]],
      [{ "attributes" => [count] }, ["schema.required", "/entities/1/attributes/0/aggregate/related_entity_ref"]]
    ].each do |student, expected|
      outcome = run({ "domain" => domain.name, "entities" => [{ "ref" => "course", "name" => "Course" }, student.merge("name" => "Student")] })

      expect(outcome.violations.map { |row| [row.code, row.pointer] }).to include(expected)
    end
    expect(Entity.where(customer_id: customer.id)).to be_empty
  end

  it "caps the length of a format_custom pattern" do
    outcome = run({ "domain" => domain.name, "entities" => [{ "name" => "Course", "attributes" => [
      { "name" => "Code", "rules" => [{ "type" => "format_custom", "pattern" => "a" * 501 }] }
    ] }] })

    expect(outcome.violations.map(&:code)).to include("schema.max_length")
  end

  it "requires label_field on an entity_entries options list" do
    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "course", "name" => "Course" },
        {
          "name" => "Application",
          "attributes" => [{
            "name" => "Course",
            "html_type" => "select",
            "options" => { "source" => "entity_entries", "entity_ref" => "course" }
          }]
        }
      ]
    })

    expect(outcome.violations.map(&:code)).to include("schema.required")
  end

  it "rejects value_field on an entity_entries options list" do
    outcome = run({
      "domain" => domain.name,
      "entities" => [
        { "ref" => "course", "name" => "Course" },
        {
          "name" => "Application",
          "attributes" => [{
            "name" => "Course",
            "html_type" => "select",
            "options" => { "source" => "entity_entries", "entity_ref" => "course", "label_field" => "title", "value_field" => "code" }
          }]
        }
      ]
    })

    expect(outcome.violations.map(&:code)).to include("schema.unknown_property")
  end

  it "requires domain" do
    outcome = run({ "entities" => [{ "name" => "Course" }] })

    expect(outcome.status).to eq("invalid")
    expect(outcome.violations.map(&:code)).to include("schema.required")
    expect(Entity.find_by(customer_id: customer.id, name: "Course")).to be_nil
  end

  it "returns not_found when the domain is missing" do
    outcome = run({ "domain" => "Missing", "entities" => [{ "name" => "Course" }] })

    expect(outcome.status).to eq("invalid")
    expect(outcome.violations.map { |violation| [violation.code, violation.pointer] })
      .to eq([["entity_domain.not_found", "/domain"]])
    expect(outcome.violations.first.details["name"]).to eq("Missing")
    expect(Entity.find_by(customer_id: customer.id, name: "Course")).to be_nil
  end

  it "does not find another tenant's domain" do
    create(:entity_domain, customer: other, name: "Foreign")
    outcome = run({ "domain" => "Foreign", "entities" => [{ "name" => "Course" }] })

    expect(outcome.status).to eq("invalid")
    expect(outcome.violations.map(&:code)).to eq(["entity_domain.not_found"])
    expect(Entity.find_by(customer_id: customer.id, name: "Course")).to be_nil
  end
end
