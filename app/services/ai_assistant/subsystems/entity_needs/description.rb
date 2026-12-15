# frozen_string_literal: true

module AiAssistant
  module Subsystems
    class EntityNeeds
      # The prompt text describing each need to the entity stage, worded the
      # way Coverage and the create_entity validator check it, so one reply
      # can pass both.
      # +handles+: { need key => { "entity_id" => id } or { "entity_ref" => ref } }
      # for every need of the build, so references name their target.
      # +person+: the person object's name, which may be an existing entity.
      # +inherited+: the slugs the person base model brings.
      # +labels+: { need key => slugs that may label a reference } for existing entities.
      class Description
        def initialize(person_model:, logins:, handles:, person:, inherited: [], labels: {})
          @person_model = person_model
          @logins = logins
          @handles = handles
          @person = person
          @inherited = inherited
          @labels = labels
        end

        def call(needs)
          @needs = needs
          needs.map { |need| describe(need) }.join("\n\n")
        end

        private

        def describe(need)
          lines = ["### #{need.name} (ref \"#{need.ref}\")", need.purpose]
          own = need.fields.reject { |name| includes?(need.references, name) || brought?(need, name) }
          lines << "- Fields people fill in: #{own.join(', ')}" if own.any?
          need.references.reject { |name| includes?(linked(need), name) }.each do |name|
            lines << "- #{name}: a reference to #{name} (#{reference(name)})."
          end
          lines << system_line(need) if need.system_fields.any?
          need.parents.each { |parent| lines << "- Its rows belong to a #{parent}: add a reference to #{parent} (#{reference(parent)})." }
          lines << "- Each record belongs to one #{@person}: add an owner reference to #{@person} (owner true, #{reference(@person)})." if owner?(need)
          lines.concat(sign_in_lines(need)) if signs_in?(need)
          lines.concat(status_lines(need)) if need.status
          lines.join("\n")
        end

        def reference(name)
          base = "html_type select, options source entity_entries"
          handle = @handles[key(name)] or return base

          target = handle["entity_id"] ? "entity_id #{handle['entity_id']}" : "entity_ref \"#{handle['entity_ref']}\""
          slugs = @labels[key(name)]
          label = slugs.present? ? "one of #{slugs.join(', ')}" : "the slug of a text field #{name} declares itself"
          "#{base}, #{target}, label_field #{label}"
        end

        def system_line(need)
          read_only = need.guarded.map { |audience| "access.editable_by.#{audience} false" }.join(" and ")
          "- Fields processing fills: #{need.system_fields.join(', ')}#{" (set #{read_only})" if read_only.present?}"
        end

        def sign_in_lines(need)
          brought = need.fields.select { |name| brought?(need, name) }
          fields = brought.any? ? "#{brought.join(', ')}, which it already brings" : "their name and email, which it already brings"
          lines = ["- These people sign in: set extends to \"#{@person_model}\". Don't declare #{fields}."]
          return lines unless referenced?(need)

          lines << "  References to #{need.name} can't show those inherited fields, so declare a text field of its own " \
                   "for their label_field, such as #{need.name.downcase} number."
        end

        def status_lines(need)
          status = need.status
          values = status["states"].map { |state| { "label" => state, "default" => (true if state == status["initial"]) }.compact.to_json }
          moves = need.transitions.map { |row| "#{row['from']} -> #{row['to']} by #{row['by'].join(', ')}" }
          [
            "- Status field \"#{status['field']}\": html_type select, options source static, values in this order: [#{values.join(', ')}]",
            moves.any? ? "  lifecycle transitions: #{moves.join('; ')}" : "  no lifecycle: no step changes it"
          ]
        end

        # Names the parent and owner lines already make references.
        def linked(need) = need.parents + (owner?(need) ? [@person] : [])

        def referenced?(person_need)
          @needs.any? { |need| includes?(linked(need) + need.references, person_need.name) }
        end

        def owner?(need) = need.owned && @person.present?
        def signs_in?(need) = need.person && @logins && @person_model.present?
        def brought?(need, name) = signs_in?(need) && @inherited.include?(EntityEntry.attribute_slug_for(name.to_s))
        def includes?(names, name) = names.any? { |row| Flows.same?(row, name) }
        def key(name) = name.to_s.squish.downcase
      end
    end
  end
end
