# frozen_string_literal: true

require "rails_helper"

RSpec.describe Operations::GetEntity do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other) { create(:customer) }
  let_it_be(:admin) { create(:user, :admin, customer: customer) }
  let_it_be(:member) { create(:user, :member, customer: customer) }
  let_it_be(:foreign_admin) { create(:user, :admin, customer: other) }
  let_it_be(:domain) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:context) { Operations::Context.new(customer: customer, actor: admin, channel: "assistant") }

  def run(id, ctx: context)
    Operations::Activities::Execute.call(operation: "get_entity", input: { "entity_id" => id }, context: ctx)
  end

  it "returns the public document for a customer-owned entity by id and does not audit" do
    course = create(:entity, customer: customer, name: "Course",
                    property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
    created = Operations::Activities::Execute.call(
      operation: "create_entity",
      input: {
        "domain" => domain.name,
        "entities" => [{
          "name" => "Student",
          "attributes" => [{ "name" => "Email", "html_type" => "email" }],
          "associations" => [{ "related_entity_id" => course.id, "display_field" => "title" }]
        }]
      },
      context: context
    )
    student_id = created.data["created"].first["id"]
    bridge = Entity.unscope(where: :status).find_by!(customer: customer, category: :bridge)

    outcome = run(student_id)
    expect(outcome.status).to eq("succeeded")
    expect(outcome.data["entity"]).to include("id" => student_id, "name" => "Student")
    expect(outcome.data["entity"]).not_to have_key("slug")
    expect(outcome.data["entity"]["associations"].first).to include(
      "related_entity_id" => course.id, "related_entity_name" => "Course", "bridge_entity_id" => bridge.id
    )
    expect(OperationInvocation.where(operation: "get_entity")).to be_empty
  end

  it "reads each of two entities that share a name by its own id" do
    first = create(:entity, customer: customer, name: "Course",
                   property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
    second = create(:entity, customer: customer, name: "Course",
                    property_schema: [{ "name" => "Code", "name_slug" => "code", "html_type" => "text" }].to_json)

    expect(run(first.id).data["entity"]).to include("id" => first.id, "attributes" => [include("slug" => "title")])
    expect(run(second.id).data["entity"]).to include("id" => second.id, "attributes" => [include("slug" => "code")])
  end

  it "returns id_not_found for another tenant's entity and for a missing id" do
    foreign = create(:entity, customer: other, name: "Foreign")

    [foreign.id, 999_999].each do |id|
      outcome = run(id)
      expect(outcome.status).to eq("invalid")
      expect(outcome.violations.map(&:code)).to eq(["entity.id_not_found"])
      expect(outcome.violations.first).to have_attributes(pointer: "/entity_id", details: { "id" => id })
      expect(outcome.violations.first.message).to include(id.to_s)
    end
  end

  it "blocks shared and bridge entities and reports trash" do
    shared = create(:entity, :shared, name: "Catalog")
    bridge = create(:entity, customer: customer, name: "assoc_x", category: :bridge)
    old = create(:entity, customer: customer, name: "Old").tap(&:soft_delete)

    expect(run(shared.id).violations.first).to have_attributes(code: "entity.not_editable", resolution: "blocked")
    expect(run(bridge.id).violations.first.code).to eq("entity.not_editable")
    expect(run(old.id).violations.first).to have_attributes(code: "entity.in_trash", resolution: "ask_user")
  end

  it "forbids a member and an admin of another customer" do
    student = create(:entity, customer: customer, name: "Student")

    [member, foreign_admin].each do |actor|
      ctx = Operations::Context.new(customer: customer, actor: actor, channel: "assistant")
      expect(run(student.id, ctx: ctx).status).to eq("forbidden")
    end
  end
end
