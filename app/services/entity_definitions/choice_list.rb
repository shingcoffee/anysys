# frozen_string_literal: true

module EntityDefinitions
  # A choice attribute (select, radio, checkbox, …) either carries its own
  # static options or draws them from another entity's entries.
  #
  # That binding is STORED as `config["entity_id"]`. A definition may also
  # bind to an entity created in the same batch through
  # `config["options_entity_ref"]`, which Persist resolves to the id once the
  # batch's entities exist. This module is the single place that knows the
  # two keys, so the catalog echo, the persist path and the update policy all
  # agree on which list an attribute is bound to.
  module ChoiceList
    ENTITY_ID_KEY = "entity_id"
    ENTITY_REF_KEY = "options_entity_ref"

    # What list an attribute reads, independent of the shape it arrived in.
    # `label_field` is display only and is deliberately absent.
    Source = Struct.new(:options_source, :entity_id, :entity_ref, keyword_init: true)

    module_function

    def names_by_id(customer_id)
      Entity.where(customer_id: customer_id).pluck(:id, :name).to_h
    end

    # Stored config → the shape the assistant is shown. A binding to an entity
    # that no longer exists is dropped rather than echoed.
    def to_prompt(config, names_by_id:)
      config = config.to_h.stringify_keys
      return config if config[ENTITY_ID_KEY].blank? || names_by_id.key?(config[ENTITY_ID_KEY].to_i)

      config.except(ENTITY_ID_KEY)
    end

    # Whether the config binds to another entity's entries, resolved or not.
    def bound?(config)
      config = config.to_h.stringify_keys
      presence_of(config[ENTITY_ID_KEY]).present? || presence_of(config[ENTITY_REF_KEY]).present?
    end

    # Config → nil for a self-contained list, or a Source. Two configs bound
    # to the same entity compare equal however the id was typed.
    def source_of(config)
      config = config.to_h.stringify_keys
      options_source = presence_of(config["options_source"])
      entity_id = presence_of(config[ENTITY_ID_KEY])
      entity_ref = presence_of(config[ENTITY_REF_KEY])
      return nil if options_source.nil? && entity_id.nil? && entity_ref.nil?

      Source.new(options_source: options_source, entity_id: entity_id, entity_ref: entity_ref)
    end

    def presence_of(value)
      value.to_s.strip.presence
    end
  end
end
