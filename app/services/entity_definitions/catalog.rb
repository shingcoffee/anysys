# frozen_string_literal: true

module EntityDefinitions
  # Snapshot of live customer-owned entity definitions in stored shape. Each
  # document carries the entity's `id`, so an echo of it through Persist
  # updates that entity; other entities are referenced by id. Keys the persist
  # path must not accept (shared, status, bridge ids) are omitted.
  class Catalog
    def self.for_customer(customer_id)
      new(customer_id).documents
    end

    def self.document_for(customer_id, id)
      new(customer_id).document_for(id)
    end

    def initialize(customer_id)
      @customer_id = customer_id
    end

    def documents
      scope.map { |entity| document(entity) }
    end

    def document_for(id)
      entity = scope.find_by(id: id)
      entity && document(entity)
    end

    private

    def scope
      Entity.where(customer_id: @customer_id)
            .non_bridge
            .by_name
            .includes(current_version: :content)
    end

    def document(entity)
      {
        "id" => entity.id,
        "name" => entity.name,
        "display_label" => entity.display_label,
        "extended_model" => entity.extended_model,
        "icon" => entity.icon,
        "color" => entity.color,
        "description" => entity.description,
        "property_schema" => property_schema(entity),
        "attribute_groups" => entity.attribute_groups_json || [],
        "associations" => associations_document(entity),
        "default_properties" => entity.default_properties_json || {},
        "referenced_template" => entity.referenced_template
      }
    end

    def property_schema(entity)
      Array(entity.property_schema_json).filter_map do |attr|
        next if attr["type"].to_s == Entity::ENTITY_REFERENCE_TYPE

        row = attr.except("entity_id")
        row = row.merge("config" => computed_config(entity, row["config"])) if row["type"].to_s == Entity::COMPUTED_TYPE
        row = row.merge("config" => option_source_config(row["config"])) if row["config"].is_a?(Hash)
        row
      end
    end

    def option_source_config(config)
      ChoiceList.to_prompt(config, names_by_id: entity_names)
    end

    def entity_names
      @entity_names ||= ChoiceList.names_by_id(@customer_id)
    end

    def computed_config(entity, config)
      config = (config || {}).stringify_keys
      if config["target_entity_id"].blank? && config["bridge_entity_id"].present?
        config["target_entity_id"] = related_entity_id(entity, config["bridge_entity_id"])
      end
      config.except("bridge_entity_id").compact
    end

    # Source direction: this entity owns the association. Target direction:
    # the related entity owns it, so it is the bridge's source participant
    # (schema[0]).
    def related_entity_id(entity, bridge_id)
      assoc = Array(entity.associations_list).find { |row| row["bridge_entity_id"].to_s == bridge_id.to_s }
      return assoc["target_entity_id"] if assoc

      bridge = Entity.where(customer_id: @customer_id, category: :bridge).find_by(id: bridge_id.to_i)
      source_ref = Array(bridge&.property_schema_json)[0]
      source_ref.is_a?(Hash) ? source_ref["entity_id"]&.to_i : nil
    end

    def associations_document(entity)
      Array(entity.associations_list).map do |assoc|
        extras = Array(assoc["additional_attributes"]).reject { |attr| attr["type"].to_s == Entity::ENTITY_REFERENCE_TYPE }
        {
          "associated_entity_id" => assoc["target_entity_id"],
          "display_field" => assoc["display_field"],
          "display_field_label" => assoc["display_field_label"],
          "additional_attributes" => extras
        }
      end
    end
  end
end
