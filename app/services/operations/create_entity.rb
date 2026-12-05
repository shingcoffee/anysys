# frozen_string_literal: true

module Operations
  class CreateEntity < Base
    key "create_entity"
    version 4
    title "Create entity"
    summary "Create one or more related customer-owned entities atomically in an existing domain. Always creates new entities, even when a name matches an existing one. Call create_domain first when starting a new sub-system. Associations, option sources, and aggregates reference existing entities by id, or entities in this same call by ref. Applies immediately."
    schema "create_entity.json"
    shared_defs "entity.defs.json"
    vocabulary EntityDefinitions::Api::Vocabulary
    annotations destructive: false, confirmation: :never

    register!

    def validate(input)
      Array.wrap(domain_missing(input["domain"])) +
        EntityDefinitions::Api::SemanticValidator.for_create(
          input.fetch("entities", []),
          customer: context.customer
        )
    end

    def plan(input)
      Array(input["entities"]).map do |spec|
        { "kind" => "entity", "action" => "created", "name" => spec["name"] }
      end
    end

    def perform(input)
      domain = EntityDomain.find_by_name(context.customer.id, input["domain"])
      missing = domain_missing(input["domain"], domain: domain)
      return Outcome.invalid(operation: self.class.key, violations: [missing]) if missing

      specs = Array(input["entities"])
      mapper = EntityDefinitions::Api::Mapper.new(customer: context.customer)
      result = EntityDefinitions::Persist.call(
        customer: context.customer,
        entities: specs.map { |spec| mapper.to_definition(spec) },
        domain: domain
      )
      unless result.ok?
        return Outcome.invalid(
          operation: self.class.key,
          violations: [Violation.new(code: "domain.invalid", details: { "errors" => result.errors })]
        )
      end

      created = specs.zip(result.created).map { |spec, id| created_row(spec, id) }
      Outcome.succeeded(
        operation: self.class.key,
        data: { "created" => created, "bridges" => result.bridges, "domain" => domain.name },
        effects: created.map { |row| { "kind" => "entity", "action" => "created", "id" => row["id"], "name" => row["name"] } }
      )
    end

    private

    def domain_missing(name, domain: :lookup)
      resolved = domain == :lookup ? EntityDomain.find_by_name(context.customer.id, name) : domain
      return if resolved

      Violation.new(pointer: "/domain", code: "entity_domain.not_found", details: { "name" => name.to_s })
    end

    def created_row(spec, id)
      entity = Entity.find_by!(customer_id: context.customer.id, id: id)
      row = {
        "id" => entity.id,
        "name" => entity.name,
        "version" => entity.display_current_version&.version_number,
        "attributes" => public_attribute_summaries(entity)
      }
      row["ref"] = spec["ref"] if spec["ref"].present?
      row
    end

    def public_attribute_summaries(entity)
      Array(entity.property_schema_json).filter_map do |attr|
        next unless attr.is_a?(Hash)
        next if attr["type"].to_s == Entity::ENTITY_REFERENCE_TYPE

        { "name" => attr["name"], "slug" => attr["name_slug"] }
      end
    end
  end
end
