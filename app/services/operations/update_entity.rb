# frozen_string_literal: true

module Operations
  class UpdateEntity < Base
    key "update_entity"
    version 3
    title "Update entity"
    summary "Change existing customer-owned entities, identified by entity_id, with a typed editor change set. Always waits for administrator approval. Read with get_entity first and pass expected_version. Do not claim the change is applied until the admin confirms."
    schema "update_entity.json"
    shared_defs "entity.defs.json"
    vocabulary EntityDefinitions::Api::Vocabulary
    annotations destructive: true, confirmation: :always
    insert_defaults false

    register!

    def validate(input)
      applied, violations = prepare(input)
      semantic = if applied.any?
        EntityDefinitions::Api::SemanticValidator.for_update(
          applied.map { |row| row[:document] },
          customer: context.customer,
          origins: applied.map { |row| row[:origins] }
        )
      else
        []
      end
      (violations + semantic).first(Operations::Schema::MAX_VIOLATIONS)
    end

    def plan(input)
      applied, = prepare(input)
      return [] if applied.empty?

      EntityDefinitions::Assistant::ChangePlan.call(
        entities: applied.map { |row| row[:document] },
        customer: context.customer,
        replace: true
      ).as_json
    end

    def snapshot(input)
      Array(input["updates"]).each_with_object({}) do |update, acc|
        acc[update["entity_id"].to_s] = editable_record(update["entity_id"])&.current_line_head_version_id
      end
    end

    def stale?(snapshot)
      return true unless snapshot.is_a?(Hash)

      snapshot.stringify_keys.any? do |id, version_id|
        record = editable_record(id)
        record.nil? || record.current_line_head_version_id != version_id
      end
    end

    def perform(input)
      mapper = EntityDefinitions::Api::Mapper.new(customer: context.customer)
      documents = Array(input["updates"]).each_with_index.map do |update, index|
        doc = EntityDefinitions::Api::SemanticValidator.catalog_document(context.customer, update["entity_id"])
        EntityDefinitions::Api::ChangeSet.apply(
          doc,
          update["changes"],
          mapper: mapper,
          pointer_prefix: Pointer.join("/updates", index, "changes")
        ).document
      end

      result = EntityDefinitions::Persist.call(customer: context.customer, entities: documents, replace: true)
      unless result.ok?
        return Outcome.invalid(
          operation: self.class.key,
          violations: [Violation.new(code: "domain.invalid", details: { "errors" => result.errors })]
        )
      end

      updated = result.updated.map { |id| updated_row(id) }
      Outcome.succeeded(
        operation: self.class.key,
        data: { "updated" => updated, "bridges" => bridges_for(result.updated) },
        effects: updated.map { |row| { "kind" => "entity", "action" => "updated", "id" => row["id"], "name" => row["name"] } }
      )
    end

    private

    def prepare(input)
      mapper = EntityDefinitions::Api::Mapper.new(customer: context.customer)
      applied = []
      violations = []

      seen = Set.new
      Array(input["updates"]).each_with_index do |update, index|
        id = update["entity_id"]
        pointer = Pointer.join("/updates", index, "entity_id")
        target = EntityDefinitions::Api::SemanticValidator.locate(customer: context.customer, id: id)
        violation = target.violation(id: id, pointer: pointer)
        if violation
          violations << violation
          next
        end

        # Two change sets for one entity would be planned separately and then
        # refused by the writer, so the admin would approve a no-op.
        unless seen.add?(target.record.id)
          violations << Violation.new(pointer: pointer, code: "entity.duplicate_update", details: { "name" => target.record.name })
          next
        end

        # expected_version guards the model's read. On approval the parked
        # snapshot (head version ids) is the stricter check, and Confirm runs it.
        if update["expected_version"] && !context.confirmed &&
           target.record.display_current_version&.version_number != update["expected_version"].to_i
          violations << Violation.new(
            pointer: Pointer.join("/updates", index, "expected_version"),
            code: "conflict.version_changed",
            details: {
              "expected" => update["expected_version"],
              "got" => target.record.display_current_version&.version_number
            }
          )
          next
        end

        doc = EntityDefinitions::Api::SemanticValidator.catalog_document(context.customer, target.record.id)
        result = EntityDefinitions::Api::ChangeSet.apply(
          doc,
          update["changes"],
          mapper: mapper,
          pointer_prefix: Pointer.join("/updates", index, "changes")
        )
        violations.concat(result.violations)
        applied << { document: result.document, origins: result.origins }
      end

      [applied, violations]
    end

    def editable_record(id)
      Entity.where(customer_id: context.customer.id).non_bridge.find_by(id: id)
    end

    def updated_row(id)
      entity = Entity.find_by!(customer_id: context.customer.id, id: id)
      {
        "id" => entity.id,
        "name" => entity.name,
        "version" => entity.display_current_version&.version_number
      }
    end

    def bridges_for(ids)
      Entity.where(customer_id: context.customer.id, id: ids).flat_map do |entity|
        Array(entity.associations_list).filter_map { |assoc| assoc["bridge_entity_name"] }
      end.uniq
    end
  end
end
