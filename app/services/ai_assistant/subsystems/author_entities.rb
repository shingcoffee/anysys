# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # The entity stage of a build: designs the entities the flows need. An
    # existing entity the flows matched an object to (its entity_id) is reused
    # when it covers what the flows need; the rest come from one completion
    # written as create_entity arguments, one item per object under the
    # object's ref, checked by Coverage and then written through the
    # create_entity operation, so its validation, quota and audit apply.
    # Problems from either go back to the model for repair.
    class AuthorEntities
      Result = Struct.new(:ok, :entities, :errors, :problems, keyword_init: true)
      ATTEMPTS = 3

      def self.call(...) = new(...).call

      def initialize(build:, flows:, chat:)
        @build = build
        @flows = flows
        @chat = chat
        @needs = EntityNeeds.call(flows: flows, brief: build.brief)
        @created = {}
      end

      def call
        gaps = coverage(existing_needs, existing_definitions)
        return failed(gaps, user_errors: existing_gaps) if gaps.any?
        return done if new_needs.empty?

        author
      end

      private

      def customer = @build.customer
      def logins? = @build.brief.logins?
      def person_model = EntityDefinitions::Capabilities.person_model(customer.id)

      def existing
        @existing ||= @needs.to_h { |need| [need.key, reusable(need)] }.compact
      end

      # The customer's own entity the flows matched, gaps and all; a shared
      # one only when it covers the need, else the customer gets its own.
      def reusable(need)
        entity = candidate(need)
        return entity unless entity&.shared?

        entity if coverage([need], { need.key => definition_of(entity) }, candidate_handles).empty?
      end

      def candidate(need)
        @candidates ||= {}
        return @candidates[need.key] if @candidates.key?(need.key)

        @candidates[need.key] = need.entity_id && domain&.entities&.non_bridge&.find_by(id: need.entity_id)
      end

      # How references name each object's entity: an existing one by id, a
      # new one by the ref its create_entity item carries.
      def handles
        @handles ||= handles_for { |need| existing[need.key] }
      end

      def candidate_handles
        @candidate_handles ||= handles_for { |need| candidate(need) }
      end

      def handles_for
        @needs.to_h do |need|
          entity = yield(need)
          [need.key, entity ? { "entity_id" => entity.id } : { "entity_ref" => need.ref }]
        end
      end

      def coverage(needs, definitions, with = handles)
        Coverage.call(needs: needs, definitions: definitions, customer_id: customer.id, logins: logins?, handles: with)
      end

      def existing_needs = @needs.select { |need| existing.key?(need.key) }
      def new_needs = @needs.reject { |need| existing.key?(need.key) }

      def existing_definitions = existing.transform_values { |entity| definition_of(entity) }

      def definition_of(entity) = { "property_schema" => Array(entity.property_schema_json), "extended_model" => entity.extended_model }

      # Gaps of a reused entity name its fields only, which the admin can act on.
      def existing_gaps
        existing_needs.filter_map do |need|
          problems = coverage([need], existing_definitions.slice(need.key))
          I18n.t("ai_assistant.subsystems.build.entity_gaps", name: existing[need.key].display_label.presence || need.name) if problems.any?
        end
      end

      def author
        messages = [{ role: "system", content: system_prompt }, { role: "user", content: instruction }]
        outcome = RepairLoop.call(chat: @chat, messages: messages, attempts: ATTEMPTS,
                                  reply: "the whole corrected create_entity arguments JSON object") do |reply|
          problems = attempt(reply)
          problems.empty? ? :written : problems
        end
        outcome.value ? done : failed(outcome.problems)
      end

      # The problems of one reply; empty once its entities are written.
      def attempt(reply)
        input = reply.merge("domain" => domain_name)
        violations, = Operations.for("create_entity").input_schema(operation_context).validate(input)
        return described(violations) if violations.any?

        problems = problems_of(input)
        return problems if problems.any?

        outcome = create(input)
        return described(outcome.violations) unless outcome.ok?

        @created = Array(outcome.data&.dig("created")).to_h { |row| [row["ref"], row["id"]] }
        []
      end

      def described(violations)
        I18n.with_locale(I18n.default_locale) { violations.map { |violation| "#{violation.pointer}: #{violation.message}" } }
      end

      def problems_of(input)
        mapper = EntityDefinitions::Api::Mapper.new(customer: customer)
        by_ref = new_needs.index_by(&:ref)
        definitions = Array(input["entities"]).grep(Hash).each_with_object({}) do |spec, acc|
          need = by_ref[spec["ref"].to_s] or next
          acc[need.key] = mapper.to_definition(spec)
        end
        coverage(new_needs, definitions)
      end

      def create(input)
        Operations::Activities::Execute.call(operation: "create_entity", input: input, context: operation_context)
      end

      def done
        entities = @needs.to_h do |need|
          entity = existing[need.key] || Entity.find_by(customer_id: customer.id, id: @created[need.ref])
          [need.name, entity && { "id" => entity.id, "name" => entity.display_label.presence || entity.name, "created" => !existing.key?(need.key) }]
        end
        missing = entities.select { |_name, row| row.nil? }.keys
        return failed(missing.map { |name| "Entity #{name} is missing." }) if missing.any?

        Result.new(ok: true, entities: entities, errors: [], problems: [])
      end

      # Only the build's domain is searched for entities to reuse.
      def domain
        return @domain if defined?(@domain)

        @domain = EntityDomain.for_customer(customer.id).find_by(id: @build.results_json["domain_id"])
      end

      def domain_name = domain&.name || @build.name

      def system_prompt
        definition = Operations.for("create_entity").tool_definition(operation_context)
        AiAssistant::Assistant::Prompt::Document.fill("subsystem_entities", "{schema}" => JSON.generate(definition[:parameters]))
      end

      def operation_context
        Operations::Context.new(customer: customer, actor: @build.user, channel: "assistant", conversation: @build.conversation)
      end

      def instruction
        reusable = existing_needs.map do |need|
          entity = existing[need.key]
          labels = label_slugs[need.key]
          label = labels.any? ? " and label_field one of #{labels.join(', ')}" : ""
          "- #{need.name}: exists as entity #{entity.id}; reference it with entity_id #{entity.id}#{label}. Don't create it."
        end
        to_create = EntityNeeds.describe(new_needs, person_model: person_model, logins: logins?, handles: handles,
                                                    person: @needs.find(&:person)&.name, labels: label_slugs,
                                                    inherited: person_model ? Coverage.inherited_slugs(customer.id, person_model) : [])
        [
          "Domain: #{domain_name}",
          "## Entities to create (one create_entity item each, carrying the ref shown)\n#{to_create}",
          reusable.any? ? "## Entities that already exist\n#{reusable.join("\n")}" : nil,
          "## Business rules\n#{rules}",
          "## Your reply\nThe create_entity arguments for every entity under \"Entities to create\", in one JSON object: " \
          "{\"domain\": #{domain_name.to_json}, \"entities\": [...]}. Run the checks under \"Before you reply, check\" first."
        ].compact.join("\n\n")
      end

      # The slugs of each reused entity's fields that may label a reference to it.
      def label_slugs
        @label_slugs ||= existing.to_h do |key, entity|
          slugs = Array(entity.property_schema_json).select { |attribute| Entities::ReferenceLabels.labelable?(attribute) }
          [key, slugs.map { |attribute| attribute["name_slug"].to_s }.compact_blank]
        end
      end

      def rules
        list = Array(@build.brief.to_h["rules"]).map { |rule| "- #{rule}" }
        list.any? ? list.join("\n") : "- (none)"
      end

      def failed(problems, user_errors: [])
        Rails.logger.warn("#{Build::LOG_TAG} build=#{@build.id} entities unusable: #{problems.join(' | ')}")
        Result.new(ok: false, entities: {}, errors: user_errors.presence || [I18n.t("ai_assistant.subsystems.build.entities_failed")],
                   problems: problems)
      end
    end
  end
end
