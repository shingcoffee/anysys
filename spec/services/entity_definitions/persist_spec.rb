# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDefinitions::Persist do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other) { create(:customer) }
  let_it_be(:domain) { create(:entity_domain, customer: customer) }

  def apply(entities, replace: false)
    Current.with_customer(customer) do
      described_class.call(entities: entities, replace: replace, domain: domain)
    end
  end

  # Limits are accepted before the subscription is created. Later catalog
  # edits deliberately cannot rewrite this customer's entitlement receipt.
  def accept_entity_limit(limit)
    plan = create(:billing_plan)
    Billing::AssignPlanLimits.call(plan: plan, limits: { "entity" => limit, "page" => 10, "member" => 1 })
    subscription = create(:billing_subscription, customer: customer, plan: plan)
    [plan, subscription]
  end

  def course_link(**overrides)
    { "associated_entity_ref" => "course", "display_field" => "name", "display_field_label" => "Name" }.merge(overrides)
  end

  def course_definition(**overrides)
    { "ref" => "course", "name" => "Course",
      "property_schema" => [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }] }.merge(overrides)
  end

  def bridge_of(entity)
    Entity.unscope(where: :status).find(entity.reload.associations_list.first["bridge_entity_id"])
  end

  describe "creating" do
    it "creates a customer-owned entity in the domain and returns its id" do
      result = apply([{ "name" => "Student", "display_label" => "Student",
                        "property_schema" => [{ "name" => "Email", "name_slug" => "email", "html_type" => "email" }] }])

      expect(result).to be_ok
      entity = Entity.find(result.created.sole)
      expect(entity.customer_id).to eq(customer.id)
      expect(entity.name).to eq("Student")
      expect(entity.property_schema_json.first["name_slug"]).to eq("email")
      expect(EntityDomainMembership.where(entity_id: entity.id, entity_domain_id: domain.id)).to exist
      expect(result.updated).to eq([])
    end

    it "creates two entities that share a name in one call, and another under that name later" do
      first = apply([{ "name" => "Student" }, { "name" => "Student" }])
      later = apply([{ "name" => "Student" }])

      expect(first).to be_ok
      expect(later).to be_ok
      ids = first.created + later.created
      expect(ids.uniq.size).to eq(3)
      expect(Entity.where(id: ids).pluck(:name)).to all(eq("Student"))
    end

    it "creates under the name of a shared entity rather than touching it" do
      shared = create(:entity, :shared, name: "Catalog")

      result = apply([{ "name" => "Catalog" }])

      expect(result).to be_ok
      owned = Entity.find(result.created.sole)
      expect(owned).not_to eq(shared)
      expect(owned.shared?).to be false
    end

    it "refuses a create without a domain of this customer" do
      result = Current.with_customer(customer) { described_class.call(entities: [{ "name" => "Loose" }]) }

      expect(result).not_to be_ok
      expect(result.errors).to eq([I18n.t("ai_assistant.assistant.apply_errors.domain_required", name: "Loose")])
    end

    it "persists valid partial generator fields with derived slugs" do
      accept_entity_limit(1)
      result = apply([{ "name" => "Student", "property_schema" => [{ "name" => "Email address", "html_type" => "email" }] }])

      expect(result).to be_ok, result.errors.inspect
      entity = Entity.find(result.created.sole)
      expect(entity.property_schema_json.first).to include("name" => "Email address", "name_slug" => "email_address")
      expect(entity).to be_valid
    end

    it "rejects explicit invalid slugs and rolls back the complete generated set" do
      accept_entity_limit(2)
      result = apply([
        { "name" => "ValidFirst", "property_schema" => [{ "name" => "Email", "html_type" => "email" }] },
        { "name" => "InvalidSecond", "property_schema" => [{ "name" => "Notes", "name_slug" => "notes.bad", "html_type" => "textarea" }] }
      ])

      expect(result).not_to be_ok
      expect(result.errors.join).to include(I18n.t("maint_core.errors.validations.property_schema_invalid_slugs", slugs: "notes.bad"))
      expect(Entity.where(customer_id: customer.id, name: %w[ValidFirst InvalidSecond])).not_to exist
    end

    it "enforces the accepted quota when the current catalog limit is increased" do
      plan, subscription = accept_entity_limit(1)
      Billing::AssignPlanLimits.call(plan: plan, limits: { "entity" => 10 })

      expect(apply([{ "name" => "First" }])).to be_ok
      result = apply([{ "name" => "Second" }])
      expect(result).not_to be_ok
      expect(subscription.reload.plan_snapshot.dig("limits", "entity")).to eq(1)
      expect(result.errors).to eq([Billing::Quota::Guard.check(customer: customer, item_key: "entity").message])
      expect(Entity.where(customer_id: customer.id, name: "Second")).not_to exist
    end

    it "keeps accepted capacity when the current catalog limit is decreased" do
      plan, subscription = accept_entity_limit(2)
      Billing::AssignPlanLimits.call(plan: plan, limits: { "entity" => 0 })

      result = apply([{ "name" => "First" }, { "name" => "Second" }])
      expect(result).to be_ok, result.errors.inspect
      expect(subscription.reload.plan_snapshot.dig("limits", "entity")).to eq(2)
      expect(result.created.size).to eq(2)
      expect(apply([{ "name" => "Third" }])).not_to be_ok
    end

    it "persists LLM-supplied attribute groups on create" do
      result = apply([{
        "name" => "Student",
        "attribute_groups" => [
          { "id" => "g_identity", "name" => "Identity", "icon" => "user", "color" => "indigo" },
          { "id" => "g_contact", "name" => "Contact", "icon" => "mail", "color" => "sky" }
        ],
        "property_schema" => [
          { "name" => "First name", "name_slug" => "first_name", "html_type" => "text", "group_id" => "g_identity" },
          { "name" => "Email", "name_slug" => "email", "html_type" => "email", "group_id" => "g_contact" }
        ]
      }])

      expect(result).to be_ok
      entity = Entity.find(result.created.sole)
      expect(entity.attribute_groups_json.map { |row| row["id"] }).to eq(%w[g_identity g_contact])
      by_slug = entity.property_schema_json.index_by { |row| row["name_slug"] }
      expect(by_slug["first_name"]["group_id"]).to eq("g_identity")
      expect(by_slug["email"]["group_id"]).to eq("g_contact")
    end

    it "does not invent groups when the definition omitted them" do
      result = apply([{ "name" => "Student", "property_schema" => [{ "name" => "Email", "name_slug" => "email", "html_type" => "email" }] }])

      expect(Entity.find(result.created.sole).attribute_groups_json).to eq([])
    end
  end

  describe "references within one call" do
    it "creates a related set and a bridge with EntityReference participant fields" do
      result = apply([
        { "name" => "Student",
          "associations" => [course_link(
            "display_field" => "title", "display_field_label" => "Title",
            "additional_attributes" => [{ "name" => "Score", "name_slug" => "score", "html_type" => "number" }]
          )] },
        course_definition("property_schema" => [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }])
      ])

      expect(result).to be_ok, result.errors.inspect
      student, course = Entity.find(result.created)
      bridge = bridge_of(student)
      expect(bridge.bridge_entity?).to be true
      expect(bridge.property_schema_json.first(2).map { |attr| attr["type"] })
        .to eq([Entity::ENTITY_REFERENCE_TYPE, Entity::ENTITY_REFERENCE_TYPE])
      expect(bridge.property_schema_json.map { |attr| attr["name_slug"] }).to include("score")
      expect(student.associations_list.first["target_entity_id"]).to eq(course.id)
      expect(result.bridges).to eq([bridge.name])
    end

    it "binds a choice list to a sibling by ref and stores the sibling's id" do
      result = apply([
        { "name" => "Enrolment", "property_schema" => [{
          "name" => "Course", "name_slug" => "course", "html_type" => "select",
          "config" => { "options_source" => "entity_entries", "options_entity_ref" => "course", "label_field" => "name" }
        }] },
        course_definition
      ])

      expect(result).to be_ok, result.errors.inspect
      enrolment, course = Entity.find(result.created)
      config = enrolment.property_schema_json.first["config"]
      expect(config).to include("entity_id" => course.id.to_s, "label_field" => "name")
      expect(config).not_to have_key("options_entity_ref")
    end

    it "keeps two same-named targets apart by ref" do
      result = apply([
        { "name" => "Student", "associations" => [course_link("associated_entity_ref" => "second")] },
        course_definition("ref" => "first"),
        course_definition("ref" => "second")
      ])

      expect(result).to be_ok, result.errors.inspect
      student, _first, second = Entity.find(result.created)
      expect(student.associations_list.first["target_entity_id"]).to eq(second.id)
    end

    it "references an existing entity by id" do
      course = create(:entity, customer: customer, name: "Course",
                               property_schema: [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }].to_json)

      result = apply([{ "name" => "Student", "associations" => [course_link("associated_entity_ref" => nil, "associated_entity_id" => course.id)] }])

      expect(result).to be_ok, result.errors.inspect
      expect(Entity.find(result.created.sole).associations_list.first["target_entity_id"]).to eq(course.id)
    end

    it "rejects a ref given to two entities, writing nothing" do
      result = apply([course_definition, course_definition])

      expect(result).not_to be_ok
      expect(result.errors).to eq([I18n.t("operations.violations.entity.duplicate_ref", ref: "course")])
      expect(Entity.where(customer_id: customer.id, name: "Course")).not_to exist
    end

    it "rolls back when an association's ref names no entity in the call" do
      result = apply([{ "name" => "Student", "associations" => [course_link("associated_entity_ref" => "missing_course")] }])

      expect(result).not_to be_ok
      expect(result.errors.join).to include("missing_course")
      expect(Entity.where(customer_id: customer.id, name: "Student")).not_to exist
    end

    it "does not resolve another tenant's entity by id" do
      foreign = create(:entity, customer: other, name: "Course",
                                property_schema: [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }].to_json)

      result = apply([{ "name" => "Student", "associations" => [course_link("associated_entity_ref" => nil, "associated_entity_id" => foreign.id)] }])

      expect(result).not_to be_ok
      expect(Entity.where(customer_id: customer.id, name: "Student")).not_to exist
    end

    it "resolves a computed onto the auto-created bridge in the same call" do
      result = apply([
        {
          "name" => "Student",
          "property_schema" => [{
            "name" => "Course count", "name_slug" => "course_count", "type" => Entity::COMPUTED_TYPE, "html_type" => "number",
            "config" => { "target_entity_ref" => "course", "function" => "count", "bridge_role" => "source" }
          }],
          "associations" => [course_link]
        },
        course_definition
      ])

      expect(result).to be_ok, result.errors.inspect
      student = Entity.find(result.created.first)
      computed = student.computed_fields.first
      expect(computed["config"]["bridge_entity_id"]).to eq(student.associations_list.first["bridge_entity_id"])
    end

    it "resolves a computed in the target direction through the related entity's association" do
      result = apply([
        { "ref" => "student", "name" => "Student", "associations" => [course_link] },
        course_definition("property_schema" => [
          { "name" => "Name", "name_slug" => "name", "html_type" => "text" },
          { "name" => "Enrollment count", "name_slug" => "enrollment_count", "type" => Entity::COMPUTED_TYPE, "html_type" => "number",
            "config" => { "target_entity_ref" => "student", "function" => "count", "bridge_role" => "target" } }
        ])
      ])

      expect(result).to be_ok, result.errors.inspect
      student, course = Entity.find(result.created)
      computed = course.computed_fields.first
      expect(computed.dig("config", "bridge_entity_id")).to eq(student.associations_list.first["bridge_entity_id"])
      expect(computed.dig("config", "bridge_role")).to eq("target")
    end
  end

  describe "updating by id" do
    let!(:existing) do
      create(:entity, customer: customer, name: "Student",
                      property_schema: [{ "name" => "Email", "name_slug" => "email", "html_type" => "email",
                                          "validators" => [{ "type" => "format_email" }] }].to_json)
    end

    it "updates the entity the id names and reports its id" do
      head = existing.current_version

      result = apply([{ "id" => existing.id, "property_schema" => [{ "name" => "Notes", "name_slug" => "notes", "html_type" => "textarea" }] }])

      expect(result).to be_ok
      expect(result.updated).to eq([existing.id])
      expect(result.created).to eq([])
      existing.reload
      expect(existing.property_schema_json.map { |attr| attr["name_slug"] }).to eq(%w[email notes])
      expect(existing.current_version.based_on_version_id).to eq(head.id)
    end

    it "renames the entity when the definition carries a new name, and keeps the name otherwise" do
      expect(apply([{ "id" => existing.id, "description" => "Kept" }])).to be_ok
      expect(existing.reload.name).to eq("Student")

      expect(apply([{ "id" => existing.id, "name" => "Learner" }])).to be_ok
      expect(existing.reload.name).to eq("Learner")
    end

    it "updates one of two same-named entities and leaves the other alone" do
      twin = create(:entity, customer: customer, name: "Student", description: "Twin")

      expect(apply([{ "id" => existing.id, "description" => "Changed" }])).to be_ok
      expect(existing.reload.description).to eq("Changed")
      expect(twin.reload.description).to eq("Twin")
    end

    it "overlays a changed attribute onto the matching field of the latest version" do
      expect(apply([{ "id" => existing.id, "property_schema" => [{ "name" => "Email", "name_slug" => "email", "html_type" => "text" }] }])).to be_ok

      email = existing.reload.property_schema_json.find { |attr| attr["name_slug"] == "email" }
      expect(email["html_type"]).to eq("text")
      expect(email["validators"]).to eq([{ "type" => "format_email" }])
    end

    it "keeps catalog groups and applies a new attribute's group_id" do
      existing.update!(attribute_groups: [{ "id" => "g_contact", "name" => "Contact", "icon" => "mail", "color" => "sky" }])

      result = apply([{ "id" => existing.id,
                        "property_schema" => [{ "name" => "Phone", "name_slug" => "phone", "html_type" => "tel", "group_id" => "g_contact" }] }])

      expect(result).to be_ok
      existing.reload
      expect(existing.attribute_groups_json.map { |row| row["id"] }).to eq(["g_contact"])
      expect(existing.property_schema_json.last).to include("name_slug" => "phone", "group_id" => "g_contact")
    end

    it "uses the LLM attribute_groups array as page order when an update restates groups" do
      groups = [
        { "id" => "g_identity", "name" => "Identity", "icon" => "user", "color" => "indigo" },
        { "id" => "g_contact", "name" => "Contact", "icon" => "mail", "color" => "sky" }
      ]
      existing.update!(attribute_groups: groups.reverse)

      expect(apply([{ "id" => existing.id, "attribute_groups" => groups }])).to be_ok
      expect(existing.reload.attribute_groups_json.map { |row| row["id"] }).to eq(%w[g_identity g_contact])
    end

    it "rejects one entity listed twice, writing nothing" do
      result = apply([{ "id" => existing.id, "description" => "First" }, { "id" => existing.id, "description" => "Second" }])

      expect(result).not_to be_ok
      expect(result.errors).to eq([I18n.t("operations.violations.entity.duplicate_update", name: "Student")])
      expect(existing.reload.description).not_to eq("First")
    end

    it "does not overwrite an inactive entity" do
      existing.soft_delete

      result = apply([{ "id" => existing.id, "description" => "Revived" }])

      expect(result).not_to be_ok
      expect(result.errors.join).to include("inactive")
      expect(Entity.unscope(where: :status).find(existing.id)).to be_inactive
    end

    it "rolls back an entire set when a later identity fails inside an outer transaction" do
      existing.soft_delete
      customer.with_lock do
        result = described_class.call(entities: [{ "name" => "CreatedFirst" }, { "id" => existing.id }], customer: customer, domain: domain)

        expect(result).not_to be_ok
        expect(result.created).to be_empty
        expect(Entity.where(customer_id: customer.id, name: "CreatedFirst")).not_to exist
      end
    end

    it "does not update another tenant's entity or a shared one" do
      foreign = create(:entity, customer: other, name: "Student")
      shared = create(:entity, :shared, name: "Catalog")

      [foreign, shared].each do |target|
        result = apply([{ "id" => target.id, "description" => "Hijacked" }])

        expect(result).not_to be_ok
        expect(target.reload.description).not_to eq("Hijacked")
      end
    end

    it "does not update a bridge entity" do
      result = apply([{ "name" => "Student", "associations" => [course_link] }, course_definition])
      bridge = bridge_of(Entity.find(result.created.first))

      update = apply([{ "id" => bridge.id, "description" => "Edited" }])

      expect(update).not_to be_ok
      expect(update.errors).to eq([I18n.t("ai_assistant.assistant.apply_errors.bridge_not_authorable")])
    end
  end

  describe "guards" do
    it "rejects EntityReference attributes in a definition" do
      result = apply([{ "name" => "Student",
                        "property_schema" => [{ "name" => "Course", "type" => Entity::ENTITY_REFERENCE_TYPE, "html_type" => "number" }] }])

      expect(result).not_to be_ok
      expect(result.errors).to eq([I18n.t("ai_assistant.assistant.apply_errors.forbidden_reference")])
    end

    it "rejects smuggled entity_id on a data attribute" do
      result = apply([{ "name" => "Student", "property_schema" => [{ "name" => "Course", "html_type" => "number", "entity_id" => "1" }] }])

      expect(result).not_to be_ok
      expect(Entity.where(customer_id: customer.id, name: "Student")).not_to exist
    end

    it "rejects customer_id on a definition" do
      result = apply([{ "name" => "Student", "customer_id" => other.id }])

      expect(result).not_to be_ok
      expect(Entity.where(name: "Student")).not_to exist
    end

    it "rejects an extended_model that is not in the customer allowlist" do
      result = apply([{ "name" => "Account", "extended_model" => "User" }])

      expect(result).not_to be_ok
      expect(result.errors.join).to include("User")
    end

    it "writes to the passed customer even when Current.customer is another tenant" do
      result = Current.with_customer(other) do
        described_class.call(entities: [{ "name" => "Pinned" }], customer: customer, domain: domain)
      end

      expect(result).to be_ok
      expect(Entity.find(result.created.sole).customer_id).to eq(customer.id)
      expect(Entity.where(customer_id: other.id, name: "Pinned")).not_to exist
    end
  end

  describe "replace mode" do
    let!(:existing) do
      create(:entity, customer: customer, name: "Student",
                      attribute_groups: [{ "id" => "g_contact", "name" => "Contact", "icon" => "mail", "color" => "sky" }],
                      property_schema: [
                        { "name" => "Email", "name_slug" => "email", "html_type" => "email", "group_id" => "g_contact" },
                        { "name" => "Notes", "name_slug" => "notes", "html_type" => "textarea" }
                      ].to_json)
    end

    it "removes attributes that the incoming schema leaves out" do
      result = apply([{ "id" => existing.id, "property_schema" => [{ "name" => "Email", "name_slug" => "email", "html_type" => "email" }] }],
                     replace: true)

      expect(result).to be_ok
      expect(existing.reload.property_schema_json.map { |attr| attr["name_slug"] }).to eq(["email"])
    end

    it "rewrites attributes in the incoming order" do
      result = apply([{ "id" => existing.id, "property_schema" => [
        { "name" => "Notes", "name_slug" => "notes", "html_type" => "textarea" },
        { "name" => "Email", "name_slug" => "email", "html_type" => "email" }
      ] }], replace: true)

      expect(result).to be_ok
      expect(existing.reload.property_schema_json.map { |attr| attr["name_slug"] }).to eq(%w[notes email])
    end

    it "replaces groups wholesale instead of merging leftovers" do
      result = apply([{
        "id" => existing.id,
        "attribute_groups" => [{ "id" => "g_identity", "name" => "Identity", "icon" => "user", "color" => "indigo" }],
        "property_schema" => [{ "name" => "Full name", "name_slug" => "full_name", "html_type" => "text", "group_id" => "g_identity" }]
      }], replace: true)

      expect(result).to be_ok
      existing.reload
      expect(existing.attribute_groups_json.map { |row| row["id"] }).to eq(["g_identity"])
      expect(existing.property_schema_json.map { |row| row["name_slug"] }).to eq(["full_name"])
    end

    it "re-inserts a computed attribute at the authored index" do
      result = apply([
        {
          "name" => "Learner",
          "property_schema" => [
            { "name" => "Email", "name_slug" => "email", "html_type" => "email" },
            { "name" => "Course count", "name_slug" => "course_count", "type" => Entity::COMPUTED_TYPE, "html_type" => "number",
              "config" => { "target_entity_ref" => "course", "function" => "count", "bridge_role" => "source" } },
            { "name" => "Notes", "name_slug" => "notes", "html_type" => "textarea" }
          ],
          "associations" => [course_link]
        },
        course_definition
      ], replace: true)

      expect(result).to be_ok, result.errors.inspect
      learner = Entity.find(result.created.first)
      expect(learner.property_schema_json.map { |attr| attr["name_slug"] }).to eq(%w[email course_count notes])
    end

    it "drops a removed association and its bridge" do
      course = create(:entity, customer: customer, name: "Course",
                               property_schema: [{ "name" => "Name", "name_slug" => "name", "html_type" => "text" }].to_json)
      expect(apply([{ "id" => existing.id, "associations" => [course_link("associated_entity_ref" => nil, "associated_entity_id" => course.id)] }])).to be_ok
      bridge = bridge_of(existing)

      result = apply([{ "id" => existing.id, "associations" => [] }], replace: true)

      expect(result).to be_ok
      expect(existing.reload.associations_list).to eq([])
      expect(bridge.reload).to be_inactive
    end
  end
end
