# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # What each business object of the flows needs from the entity designed
    # for it: the fields steps capture and processing fills, the record its
    # rows belong to, the member it belongs to, and its status lifecycle
    # worked out from the steps (Lifecycles). A field naming another object
    # is a reference to it. An object the flows matched to an existing
    # entity carries its entity_id; every need also gets a ref, the
    # create_entity handle other entities in the same call reference it by.
    class EntityNeeds
      Need = Data.define(:name, :purpose, :person, :fields, :references, :system_fields, :parents, :owned, :status, :transitions,
                         :guarded, :entity_id, :ref) do
        def key = name.to_s.squish.downcase
        def logins? = person
      end

      REF_PATTERN = /\A[a-z][a-z0-9_]{0,39}\z/

      def self.call(...) = new(...).call

      def initialize(flows:, brief:)
        @flows = flows
        @brief = brief
      end

      def call
        lifecycles = Lifecycles.call(@flows)
        refs = Set.new
        @flows.objects.each_with_index.map do |object, index|
          person = object["person"] == true
          fields = @flows.captured_fields(object)
          Need.new(
            name: object["name"].to_s.squish, purpose: object["purpose"].to_s, person: person,
            fields: fields, references: references(object, fields), system_fields: @flows.system_fields(object),
            parents: @flows.parents(object).map { |row| row["name"].to_s.squish },
            owned: !person && @flows.member_owned?(object),
            status: @flows.status(object), transitions: lifecycles.fetch(object["name"].to_s.squish.downcase, []),
            guarded: guarded_audiences(object),
            entity_id: object["entity_id"].is_a?(Integer) ? object["entity_id"] : nil,
            ref: unique_ref(object["name"], index, refs)
          )
        end
      end

      # The prompt text describing +needs+ to the model, in its order (Description).
      def self.describe(needs, **) = Description.new(**).call(needs)

      private

      # The fields naming another object of the flows, in step order.
      def references(object, fields)
        others = @flows.objects.reject { |row| row.equal?(object) }
        fields.select { |name| others.any? { |row| Flows.same?(row["name"], name) } }.map { |name| name.to_s.squish }
      end

      def unique_ref(name, index, taken)
        base = name.to_s.parameterize(separator: "_")[0, 36].to_s.delete_suffix("_")
        base = "object_#{index + 1}" unless base.match?(REF_PATTERN)
        ref = base
        suffix = 1
        ref = "#{base[0, 36]}_#{suffix += 1}" while taken.include?(ref)
        taken << ref
        ref
      end

      # Members and visitors may not type values processing works out, so
      # those fields are read-only to the audiences whose pages save the object.
      def guarded_audiences(object)
        @flows.steps_on(object).map { |journey, _step| @flows.audience(journey) }.uniq - [EntityAttributeAudience::ADMIN]
      end
    end
  end
end
