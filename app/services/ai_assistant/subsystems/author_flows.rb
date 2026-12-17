# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # The journey stage of a build: one completion that analyses the brief and
    # designs every journey of the build's domain at once (schemas/flows.json),
    # in business terms, before any entity exists. The reply is checked against
    # the schema, FlowCheck and the domain's entities, and the problems go back
    # to the model for repair. The model may ask the admin once, only about a
    # decision it can't make itself; asked again, it is told to decide.
    # An admin-only build designs staff journeys from its own document and the
    # schema narrowed for it (Flows.schema(admin_only: true)).
    class AuthorFlows
      Result = Struct.new(:status, :flows, :questions, :errors, keyword_init: true)
      ATTEMPTS = 3
      ENTITY_LIMIT = 40
      NO_MORE_QUESTIONS = "The admin can't be asked again. Decide from the brief and the answers, and list what you assumed under not_covered."
      ASK_INSTEAD = 'Reply with {"questions": [...]} instead only when a decision that changes the flows is still open and ' \
                    "you can't decide it sensibly yourself; never ask the admin to confirm or approve the design."

      def self.call(...) = new(...).call

      def initialize(build:, chat:, may_ask: true)
        @build = build
        @chat = chat
        @may_ask = may_ask
      end

      def call
        messages = [{ role: "system", content: system_prompt }, { role: "user", content: instruction }]
        outcome = RepairLoop.call(chat: @chat, messages: messages, attempts: ATTEMPTS,
                                  reply: "the whole corrected flows object, with every journey of the domain") { |reply| review(reply) }
        outcome.value || failed(outcome.problems)
      end

      private

      def brief = @build.brief
      def domain_name = brief.domain_name
      def admin_only? = @build.admin_only?

      # A Result when the reply can be used, otherwise its problems.
      def review(reply)
        return ask(reply["questions"]) if reply.key?("questions") && !reply.key?("journeys")

        problems = Flows.schema_errors(reply, admin_only: admin_only?)
        problems = FlowCheck.call(flows: Flows.new(reply), brief: brief, existing: reused_facts(reply)) + foreign_entities(reply) if problems.empty?
        problems.empty? ? Result.new(status: :flows, flows: reply, questions: [], errors: []) : problems
      end

      def ask(raw)
        questions = AiAssistant::Assistant::Questions.sanitize(raw)
        return [NO_MORE_QUESTIONS] unless @may_ask && questions.any?

        Result.new(status: :questions, questions: questions, errors: [])
      end

      # Objects reuse only the domain entities the prompt lists.
      def foreign_entities(reply)
        Flows.new(reply).objects.filter_map do |object|
          id = object["entity_id"]
          next if id.nil? || existing_entities.key?(id)

          "Object #{object['name']}: entity_id #{id} is not one of the #{domain_name} domain's entities listed; " \
            "leave entity_id out for a new object."
        end
      end

      def system_prompt
        AiAssistant::Assistant::Prompt::Document.fill(admin_only? ? "subsystem_flows_admin" : "subsystem_flows",
                                                      "{schema}" => JSON.pretty_generate(Flows.schema(admin_only: admin_only?)))
      end

      def instruction
        listed = existing_entities.map { |id, name| "- #{id}: #{name}" }.join("\n")
        [
          "## Brief\n```json\n#{JSON.pretty_generate(brief.to_h)}\n```",
          section("Answers the admin gave", AnswerHistory.text(@build)),
          section("Entities the #{domain_name} domain already has (id: name)", listed),
          answer
        ].compact.join("\n\n")
      end

      def answer
        task = "## Your reply\nDesign every journey of the #{domain_name} domain now, in this one reply: one JSON object " \
               "with all of its objects and all of its journeys, matching the schema above."
        "#{task} #{@may_ask ? ASK_INSTEAD : NO_MORE_QUESTIONS}"
      end

      def section(title, body) = body.to_s.strip.present? ? "## #{title}\n#{body.to_s.strip}" : nil

      # Database facts for objects that reuse a domain entity: ownership kind
      # and whether this customer already has a launched public page on it.
      def reused_facts(reply)
        Flows.new(reply).objects.each_with_object({}) do |object, facts|
          entity = existing_entity_records[object["entity_id"]] || existing_entity_records[object["entity_id"].to_i]
          next unless entity

          facts[entity.id] = { kind: People::Ownership.kind(entity), visitor_written: visitor_written?(entity) }
        end
      end

      def visitor_written?(entity)
        Page.where(customer_id: @build.customer_id).launched.for_entity(entity.id)
            .for_audience(EntityAttributeAudience::PUBLIC).exists?
      end

      # The flows may run before the build creates the domain; a new domain has
      # no entities to reuse.
      def existing_entity_records
        @existing_entity_records ||= begin
          domain = EntityDomain.find_by_name(@build.customer_id, domain_name)
          entities = domain ? domain.entities.non_bridge.order(:name, :id).limit(ENTITY_LIMIT) : Entity.none
          entities.index_by(&:id)
        end
      end

      def existing_entities
        @existing_entities ||= existing_entity_records.transform_values { |entity| entity.display_label.presence || entity.name }
      end

      def failed(problems)
        Rails.logger.warn("#{Build::LOG_TAG} build=#{@build.id} flows unusable: #{problems.join(' | ')}")
        Result.new(status: :failed, questions: [], errors: problems)
      end
    end
  end
end
