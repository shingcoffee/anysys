# frozen_string_literal: true

module EntityDefinitions
  # Persists a related set of customer-owned entity definitions for one tenant.
  # A definition carrying `id` updates that entity; one without creates a new
  # entity in `domain` (required for a create), reachable from the rest of the
  # batch through its `ref`. New bridges join the domain of the entity that
  # declares them. `created` and `updated` are entity ids in batch order.
  class Persist
    Result = Data.define(:created, :updated, :bridges, :errors) do
      def ok? = errors.empty?
    end

    def self.call(...) = new(...).call

    def initialize(entities:, customer: nil, replace: false, domain: nil)
      @entities = entities
      @customer = customer
      @replace = replace
      @domain = domain
    end

    def call
      customer = @customer.presence || Current.customer
      return failure([I18n.t("ai_assistant.assistant.apply_errors.no_customer")]) unless customer

      normalized = Normalizer.call(@entities)
      return failure(normalized.errors) unless normalized.ok?

      writer = Writer.new(normalized.definitions, customer: customer, replace: @replace, domain: @domain)
      Current.with_customer(customer) { writer.run }
      Result.new(created: writer.created, updated: writer.updated, bridges: writer.bridges, errors: [])
    rescue Writer::Failed => e
      failure(e.messages)
    end

    private

    def failure(errors)
      Result.new(created: [], updated: [], bridges: [], errors: Array(errors))
    end

    # Writes definitions inside one transaction. Raises Failed to roll back.
    #
    # The assignment phase lives in DefinitionAssignment because the
    # assistant's change plan replays it on an unsaved copy to predict this
    # write. Anything moved out of there and back into this class stops being
    # part of what the admin reviews.
    class Writer
      include DefinitionAssignment

      class Failed < StandardError
        attr_reader :messages

        def initialize(messages)
          @messages = Array(messages)
          super(@messages.join(" "))
        end
      end

      # One definition and the record it writes. `body` holds what the first
      # pass could not finish.
      Slot = Struct.new(:definition, :record, :body)

      attr_reader :created, :updated, :bridges

      def initialize(definitions, customer:, replace: false, domain: nil)
        @definitions = definitions
        @customer = customer
        @domain = domain
        @replace = replace
        @created = []
        @updated = []
        @bridges = []
        @slots = []
        @by_ref = {}
        @by_id = {}
      end

      def run
        @customer.with_lock(requires_new: true) do
          persist_identities
          persist_option_sources
          persist_associations
          persist_computed
        end
        true
      end

      private

      def fail!(messages)
        raise Failed, messages
      end

      def tenant_id
        @customer.id
      end

      def persist_identities
        @definitions.each do |definition|
          record = definition.key?("id") ? update_entity!(definition) : create_entity!(definition)
          register!(definition, record)
        end
      end

      def register!(definition, record)
        ref = definition["ref"].to_s.strip
        if ref.present?
          fail!(I18n.t("operations.violations.entity.duplicate_ref", ref: ref)) if @by_ref.key?(ref)
          @by_ref[ref] = record
        end
        @by_id[record.id] = record
      end

      def create_entity!(definition)
        name = definition["name"].to_s.strip
        fail!(I18n.t("ai_assistant.assistant.apply_errors.name_blank")) if name.blank?
        unless @domain&.customer_id == tenant_id
          fail!(I18n.t("ai_assistant.assistant.apply_errors.domain_required", name: name))
        end
        guard = Billing::Quota::Guard.check(customer: @customer, item_key: "entity")
        fail!(guard.message) unless guard.allowed?

        record = Entity.new
        assign_identity(record, definition, name)
        assign_definition_body(record, definition)
        save_entity!(record)
        EntityDomains::Memberships.place!(record, @domain)
        @created << record.id
        record
      end

      def update_entity!(definition)
        record = find_existing(definition["id"])
        fail!(I18n.t("ai_assistant.assistant.apply_errors.target_not_found", name: definition["id"])) if record.nil?
        # Two definitions for one entity would write the first and then partly
        # overwrite it, and only one of them could have been reviewed.
        fail!(I18n.t("operations.violations.entity.duplicate_update", name: record.name)) if @by_id.key?(record.id)
        fail!(I18n.t("ai_assistant.assistant.apply_errors.inactive", name: record.name)) if record.inactive?
        fail!(I18n.t("ai_assistant.assistant.apply_errors.bridge_not_authorable")) if record.bridge_entity?
        fail!(I18n.t("ai_assistant.assistant.apply_errors.forbidden_identity")) unless record.customer_owned?

        assign_identity(record, definition, definition["name"].to_s.strip.presence || record.name)
        assign_definition_body(record, definition)
        save_entity!(record)
        @updated << record.id
        record
      end

      def find_existing(id)
        Entity.unscope(where: :status).where(customer_id: tenant_id).lock.find_by(id: id.to_i)
      end

      # The record mutation itself is shared with the change plan; what stays
      # here is the bookkeeping the second pass needs.
      def assign_definition_body(record, definition)
        @slots << Slot.new(definition, record, assign_body(record, definition, replace: @replace))
      end

      def save_entity!(record)
        fail!(record.errors.full_messages) unless record.save
      end

      # The batch's own entities first, then the tenant's other non-bridge
      # entities. Another tenant's id resolves to nothing.
      def resolve_entity(id:, ref:)
        return @by_ref[ref] if ref.present?

        @by_id[id] || Entity.where(customer_id: tenant_id).non_bridge.find_by(id: id)
      end

      # A choice attribute may draw its list from another entity's entries.
      # The binding is resolved here, once every entity in the batch exists,
      # so a ref to a sibling definition becomes that entity's id.
      def persist_option_sources
        @slots.each do |slot|
          record = slot.record
          schema = Array(record.property_schema_json)
          next unless schema.any? { |attr| dynamic_options?(attr) }

          record.property_schema_json = schema.map do |attr|
            dynamic_options?(attr) ? attr.merge("config" => resolved_option_source(attr)) : attr
          end
          save_entity!(record)
        end
      end

      def dynamic_options?(attr)
        attr.is_a?(Hash) && ChoiceList.bound?(attr["config"])
      end

      def resolved_option_source(attr)
        config = attr["config"].to_h
        id = config[ChoiceList::ENTITY_ID_KEY]
        ref = config[ChoiceList::ENTITY_REF_KEY]
        target = target_for(id, ref)
        fail!(I18n.t("ai_assistant.assistant.apply_errors.target_not_found", name: target_label(id, ref))) if target.nil?

        config.except(ChoiceList::ENTITY_REF_KEY, "options").merge(
          "options_source" => Capabilities::ENTITY_ENTRIES_OPTIONS_SOURCE,
          ChoiceList::ENTITY_ID_KEY => target.id.to_s
        )
      end

      def persist_associations
        @slots.each do |slot|
          next unless slot.definition.key?("associations")

          record = slot.record
          record.associations_json = carry_bridges(
            record.associations_list,
            stored_associations(record, slot.definition["associations"])
          )
          save_entity!(record)
          fail!(record.errors[:associations].presence || record.errors.full_messages) unless record.sync_bridge_entities!
          record.reload
          EntityDomains::Memberships.place_bridges!(record)
          Array(record.associations_list).each do |assoc|
            @bridges << assoc["bridge_entity_name"] if assoc["bridge_entity_name"].present?
          end
        end
        @bridges.uniq!
      end

      def persist_computed
        @slots.each do |slot|
          computed_attrs = slot.body.computed_attributes
          next if computed_attrs.blank?

          record = slot.record
          resolved = computed_attrs.map { |field| resolve_computed(record, field) }
          record.property_schema_json = if @replace
            reinsert_computed(record.property_schema_json, resolved, slot.body.computed_slots)
          else
            merge_attributes(record.property_schema_json, resolved)
          end
          apply_grouping!(record, slot.body.incoming_groups, replace: @replace)
          save_entity!(record)
        end
      end
    end
  end
end
