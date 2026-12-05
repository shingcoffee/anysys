# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # What each business object of the flows needs from the entity designed
    # for it: the fields steps capture and processing fills, the record its
    # rows belong to, the member it belongs to, and its status lifecycle
    # worked out from the steps (Lifecycles). An object the flows matched to
    # an existing entity carries its entity_id; every need also gets a ref,
    # the create_entity handle other entities in the same call reference it by.
    class EntityNeeds
      Need = Data.define(:name, :purpose, :person, :fields, :system_fields, :parents, :owned, :status, :transitions, :guarded,
                         :entity_id, :ref) do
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
          Need.new(
            name: object["name"].to_s.squish, purpose: object["purpose"].to_s, person: person,
            fields: @flows.captured_fields(object), system_fields: @flows.system_fields(object),
            parents: @flows.parents(object).map { |row| row["name"].to_s.squish },
            owned: !person && @flows.member_owned?(object),
            status: @flows.status(object), transitions: lifecycles.fetch(object["name"].to_s.squish.downcase, []),
            guarded: guarded_audiences(object),
            entity_id: object["entity_id"].is_a?(Integer) ? object["entity_id"] : nil,
            ref: unique_ref(object["name"], index, refs)
          )
        end
      end

      # The prompt text describing +needs+ to the model, in its order.
      # +handles+: { need key => { "entity_id" => id } or { "entity_ref" => ref } }
      # for every need of the build, so references name their target, and
      # +person+ the person object's name, which may be an existing entity.
      def self.describe(needs, person_model:, logins:, handles:, person:)
        needs.map { |need| describe_one(need, person, person_model, logins, handles) }.join("\n\n")
      end

      def self.handle_text(handles, name)
        handle = handles[name.to_s.squish.downcase] or return ""
        handle["entity_id"] ? "entity_id #{handle['entity_id']}" : "entity_ref \"#{handle['entity_ref']}\""
      end

      def self.describe_one(need, person, person_model, logins, handles)
        lines = ["### #{need.name} (ref \"#{need.ref}\")", need.purpose]
        lines << "- Fields people fill in: #{need.fields.join(', ')}" if need.fields.any?
        if need.system_fields.any?
          read_only = need.guarded.map { |audience| "access.editable_by.#{audience} false" }.join(" and ")
          lines << "- Fields processing fills: #{need.system_fields.join(', ')}#{read_only.present? ? " (set #{read_only})" : ''}"
        end
        need.parents.each do |parent|
          lines << "- Its rows belong to a #{parent}: add a reference to #{parent} (options source entity_entries, #{handle_text(handles, parent)})."
        end
        if need.owned && person
          lines << "- Each record belongs to one #{person}: add an owner reference to #{person} (owner true, #{handle_text(handles, person)})."
        end
        if need.person && logins && person_model
          lines << "- These people sign in: extends #{person_model}; leave out the name and email fields it brings."
        end
        lines.concat(status_lines(need)) if need.status
        lines.join("\n")
      end

      def self.status_lines(need)
        status = need.status
        moves = need.transitions.map { |row| "#{row['from']} -> #{row['to']} by #{row['by'].join(', ')}" }
        [
          "- Status field \"#{status['field']}\" (select): states #{status['states'].join(', ')}; default option #{status['initial']}.",
          moves.any? ? "  lifecycle transitions: #{moves.join('; ')}" : "  no lifecycle (no step changes it)"
        ]
      end
      private_class_method :describe_one, :status_lines, :handle_text

      private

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
