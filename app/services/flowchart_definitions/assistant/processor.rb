# frozen_string_literal: true

module FlowchartDefinitions
  module Assistant
    # Second chat completion of an assistant turn: one flowchart, with a
    # bounded LLM repair round-trip (AiAssistant::Assistant::DocumentRepair)
    # when validation fails. Confirmation is pinned to the first persistable
    # document so a repair cannot self-approve an update.
    class Processor
      MAX_REPAIR = 2
      LOG_TAG = "[flowchart_definitions.assistant]"
      # `created` / `updated` name the written flowchart for display;
      # `created_id` / `updated_id` identify it.
      Message = Struct.new(:body, :status, :created, :updated, :created_id, :updated_id, :proposal, :intent,
                           keyword_init: true)

      # `screen` is an optional callable taking the normalized document and
      # returning extra error strings; they go through the same repair loop as
      # validation errors, so a caller can refuse content the validators allow.
      # `replaceable` is the id of the one flowchart the caller already
      # approved rewriting; repairs still run, and an update of any other
      # flowchart still waits for confirmation.
      # `catalog_entity_ids` limits the prompt's entity catalog and `domain_id`
      # everything it lists to one domain (see
      # AiAssistant::Assistant::Prompt::Context).
      # `prompt_messages` are the messages `text` was written from, when the
      # caller composed its own; repairs continue them.
      def self.call(conversation:, customer:, chat:, text: nil, confirmed: false,
                    write_guard: nil, screen: nil, replaceable: nil, catalog_entity_ids: nil, domain_id: nil,
                    prompt_messages: nil)
        new(
          conversation: conversation,
          customer: customer,
          chat: chat,
          text: text,
          confirmed: confirmed,
          write_guard: write_guard,
          screen: screen,
          replaceable: replaceable,
          catalog_entity_ids: catalog_entity_ids,
          domain_id: domain_id,
          prompt_messages: prompt_messages
        ).call
      end

      def initialize(conversation:, customer:, chat:, text:, confirmed:, write_guard:, screen:, replaceable: nil,
                     catalog_entity_ids: nil, domain_id: nil, prompt_messages: nil)
        @conversation = conversation
        @customer = customer
        @chat = chat
        @text = text
        @confirmed = confirmed
        @write_guard = write_guard
        @screen = screen
        @replaceable = replaceable
        @catalog_entity_ids = catalog_entity_ids
        @domain_id = domain_id
        @prompt_messages = prompt_messages
      end

      def call
        text = @text.presence || complete(prompt_messages)
        return vendor_failure if text.nil?

        extraction = Extraction.parse(text)
        return invalid_extraction unless extraction.valid?
        unless extraction.persistable?
          return Message.new(body: extraction.reply, status: "complete", intent: extraction.intent)
        end

        persist_with_repair(extraction, confirmed: @confirmed)
      end

      private

      def persist_with_repair(extraction, confirmed:)
        (MAX_REPAIR + 1).times do |attempt|
          decision = UpdatePolicy.call(
            flowchart: extraction.flowchart,
            customer: @customer,
            confirmed: confirmed,
            replaceable: @replaceable
          )
          return awaiting_confirmation(extraction, decision) unless decision.permitted?

          normalized = Normalizer.call(extraction.flowchart)
          errors = SchemaValidator.call(extraction).errors +
                   GraphValidator.call(normalized: normalized, customer: @customer).errors +
                   Array(@screen&.call(normalized))
          if errors.empty?
            result = guarded_persist(normalized)
            return Message.new(
              body: success_body(extraction.reply, result),
              status: "complete",
              created: result.created,
              updated: result.updated,
              created_id: result.created_id,
              updated_id: result.updated_id
            ) if result.ok?

            errors = result.errors
          end

          return give_up(extraction, errors) if confirmed || attempt >= MAX_REPAIR

          repaired = repaired_extraction(extraction, errors)
          return give_up(extraction, errors) if repaired.nil?

          extraction = repaired
        end
      end

      def guarded_persist(normalized)
        AiAssistant::Assistant::GenerationWriteGuard.wrap(@write_guard) do
          Persist.call(normalized: normalized, customer: @customer)
        end
      end

      def repaired_extraction(extraction, errors)
        repair.call(document: extraction.as_json, errors: errors)
      end

      def repair
        @repair ||= AiAssistant::Assistant::DocumentRepair.new(
          conversation: @conversation,
          chat: @chat,
          mode: :flowchart,
          instructions: "flowchart_repair",
          parser: Extraction,
          catalog_entity_ids: @catalog_entity_ids,
          domain_id: @domain_id,
          prompt_messages: @prompt_messages
        )
      end

      def complete(messages) = AiAssistant::Providers.success_text(@chat.call(messages))

      def prompt_messages
        @prompt_messages || AiAssistant::Assistant::PromptBuilder.call(
          conversation: @conversation,
          mode: :flowchart,
          catalog_entity_ids: @catalog_entity_ids,
          domain_id: @domain_id
        )
      end

      def success_body(reply, result)
        prose = reply unless @confirmed && result.updated.present?
        notes = []
        notes << I18n.t("ai_assistant.assistant.apply_flowchart_created", names: result.created) if result.created.present?
        notes << I18n.t("ai_assistant.assistant.apply_flowchart_updated", names: result.updated) if result.updated.present?
        AiAssistant::Assistant::Markdown.compose(prose, notes)
      end

      def awaiting_confirmation(extraction, decision)
        record = Flowchart.find_by(customer_id: @customer.id, id: decision.existing_ids)
        Message.new(
          # Its own key, not the entity one: the entity wording points at the
          # change panel below the reply, and ProposedChangesComponent only
          # renders an entity proposal. A flowchart update is still confirmed
          # by replying with a yes.
          body: [extraction.reply, I18n.t("ai_assistant.assistant.flowchart_needs_confirmation")].join(" ").strip,
          status: "complete",
          proposal: AiAssistant::Assistant::PendingConfirmation.build(
            kind: "flowchart",
            document: extraction.as_json,
            customer: @customer,
            record: record
          )
        )
      end

      def give_up(extraction, errors)
        Message.new(
          body: [extraction.reply, Array(errors).map(&:to_s).reject(&:blank?).join(" ")].join(" ").strip,
          status: "complete"
        )
      end

      def invalid_extraction
        Message.new(body: I18n.t("ai_assistant.assistant.extraction_invalid"), status: "failed")
      end

      def vendor_failure
        Message.new(body: I18n.t("ai_assistant.assistant.flowchart_reply_failed"), status: "failed")
      end
    end
  end
end
