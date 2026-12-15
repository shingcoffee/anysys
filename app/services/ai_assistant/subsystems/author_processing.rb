# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Writes the processing one form page of a build needs: one flowchart
    # completion through the assistant's flowchart pass, with the build's
    # Screen added to its validation. Processing written earlier for the same
    # need, by an interrupted run of this build or by an earlier build, is
    # rewritten in place by its id. A missing value comes back as questions
    # for the admin instead of a guess.
    class AuthorProcessing
      Result = Struct.new(:status, :flowchart, :questions, :needs_setup, :errors, keyword_init: true)
      Extraction = FlowchartDefinitions::Assistant::Extraction
      GEOMETRY = %w[x y width height].freeze

      def self.call(...) = new(...).call

      # +written_id+: the flowchart an interrupted run of this need wrote;
      # +on_write+ is called with the written flowchart's id inside the
      # write's transaction, and rolls the write back when it returns false
      # (the build was cancelled). +write_lock+ is held around the write; a
      # build writing several needs at once passes the one its other writes
      # hold.
      def initialize(build:, need:, page:, chat:, written_id: nil, on_write: ->(_id) { true }, write_lock: Monitor.new)
        @build = build
        @need = need
        @page = page
        @chat = chat
        @written_id = written_id
        @on_write = on_write
        @write_lock = write_lock
      end

      def call
        text = complete(messages)
        return unwritten(I18n.t("ai_assistant.assistant.flowchart_reply_failed")) if text.nil?

        extraction = Extraction.parse(text)
        extraction = reformatted(text) || extraction unless usable?(extraction)
        return failed(I18n.t("ai_assistant.assistant.extraction_invalid")) unless extraction.valid?
        return asking(extraction.questions.presence || reply_question(extraction)) if extraction.intent == Extraction::Intent::CLARIFY
        return failed(extraction.reply.presence || I18n.t("ai_assistant.assistant.extraction_invalid")) unless extraction.persistable?

        apply(extraction)
      end

      private

      def name = @need["name"].to_s

      def earlier
        return @earlier if defined?(@earlier)

        @earlier = (@written_id && Flowchart.find_by(customer_id: @build.customer_id, id: @written_id)) ||
                   EarlierProcessing.find(@build, @need)
      end

      # The model never picks the flowchart it writes: the document updates
      # the earlier processing by its id, or creates a new flowchart.
      def apply(extraction)
        flowchart = extraction.flowchart.except("id").merge("name" => name)
        flowchart["id"] = earlier.id if earlier
        document = extraction.as_json.merge("flowchart" => flowchart, "updates_confirmed" => false)
        normalized = FlowchartDefinitions::Normalizer.call(document["flowchart"])
        return asking([value_question]) if screen.unknown_values(normalized).any?

        message = FlowchartDefinitions::Assistant::Processor.call(
          conversation: @build.conversation, customer: @build.customer, chat: @chat,
          text: document.to_json, screen: method(:screening), replaceable: earlier&.id, write_guard: recording_write,
          catalog_entity_ids: catalog_entity_ids, domain_id: domain_id, prompt_messages: messages
        )
        written_id = message.created_id || message.updated_id
        flowchart = written_id && Flowchart.find_by(customer_id: @build.customer_id, id: written_id)
        return unwritten(message.body) unless flowchart

        Result.new(status: :created, flowchart: flowchart, questions: [], needs_setup: needs_setup(extraction, normalized), errors: [])
      end

      # The write commits together with the build recording its id, so a
      # worker that dies right after it leaves nothing a re-run doesn't know
      # of; a cancelled build rolls it back.
      def recording_write
        lambda do |&write|
          @write_lock.synchronize do
            Flowchart.transaction do
              result = write.call
              written_id = result.created_id || result.updated_id if result.ok?
              raise ModelCall::Stopped if written_id && !@on_write.call(written_id)

              result
            end
          end
        end
      end

      # A secret the first document tried to fill was repaired away, so it is
      # listed even when the model forgot to name it.
      def needs_setup(extraction, normalized)
        secrets = screen.secrets(normalized).map do |action, field|
          I18n.t("ai_assistant.subsystems.build.secret_setup",
                 step: I18n.t("flowchart_actions.#{action}.label", default: action),
                 field: I18n.t("flowchart_actions.#{action}.fields.#{field}.label", default: field))
        end
        (extraction.needs_setup + secrets).uniq
      end

      def complete(list) = AiAssistant::Providers.success_text(@chat.call(list))

      # Repairs continue these, so they still see the build request.
      def messages
        @messages ||= AiAssistant::Assistant::PromptBuilder.call(
          conversation: @build.conversation, mode: :processing, catalog_entity_ids: catalog_entity_ids, domain_id: domain_id
        ) + [{ role: "user", content: instruction }]
      end

      def usable?(extraction)
        extraction.persistable? || (extraction.valid? && extraction.intent == Extraction::Intent::CLARIFY)
      end

      # A reply that is not the document (prose, a chat turn, no flowchart)
      # gets one more chance before it ends the need.
      def reformatted(text)
        retry_text = complete(messages + [
          { role: "assistant", content: text },
          { role: "user", content: AiAssistant::Assistant::Prompt::Document.read("subsystem_processing_reformat") }
        ])
        extraction = retry_text && Extraction.parse(retry_text)
        extraction if extraction && usable?(extraction)
      end

      # The build's entities, not the whole workspace's: every entity the
      # catalog lists is sent again on each call and repair.
      def catalog_entity_ids
        built = (@build.results_json["entities"] || {}).values.filter_map { |row| row && row["id"] }
        [@need["entity_id"], *built].compact.uniq
      end

      # Everything else the prompt lists (domains, flowcharts, mentions) stays
      # within the build's domain too.
      def domain_id = @build.results_json["domain_id"]

      def instruction
        values = Array(@need["values"]).map { |row| "- #{row["label"]}: #{row["value"]}" }
        AiAssistant::Assistant::Prompt::Document.fill(
          "subsystem_processing",
          "{name}" => name,
          "{audience}" => @need["audience"],
          "{page}" => @page.name,
          "{entity}" => @need["entity"],
          "{entity_id}" => @need["entity_id"],
          "{purpose}" => @need["purpose"],
          "{values}" => values.any? ? values.join("\n") : "- (none)",
          "{answers}" => answers.presence || "- (none)",
          "{current}" => current
        )
      end

      def current
        return "" unless earlier

        flowchart = { "id" => earlier.id, "name" => earlier.name, "description" => earlier.description.to_s,
                      "elements" => Array(earlier.elements).map { |element| element.except(*GEOMETRY) },
                      "connections" => Array(earlier.connections) }
        text = AiAssistant::Assistant::Prompt::Document.fill("subsystem_processing_rewrite",
                                                             "{name}" => earlier.name, "{flowchart}" => flowchart.to_json)
        "\n#{text}\n"
      end

      def answers = AnswerHistory.text(@build)

      def screen = @screen ||= Screen.for(@build.conversation, filled: filled_fields)

      # The page binds this processing only if it compiles against the page's
      # entity, so that check joins the repair loop instead of failing the
      # binding stage afterwards.
      def screening(normalized)
        draft = Flowchart.new(customer_id: @build.customer_id, name: name, configuration: normalized.configuration.to_json)
        screen.errors(normalized) + Flowcharts::Compatibility.problems(draft, @page.entity)
      end

      # Pages::AudienceGuard ties a member's record to their own person record,
      # and locked inputs carry records an earlier step picked.
      def filled_fields
        owner = People::Ownership.owner_reference(@page.entity)&.slug if @need["audience"].to_s == EntityAttributeAudience::MEMBER
        [owner, *@page.input_slugs].compact.map(&:to_s)
      end

      def reply_question(extraction)
        AiAssistant::Assistant::Questions.sanitize([{ "prompt" => extraction.reply, "type" => "text" }])
      end

      def value_question
        { "prompt" => I18n.t("ai_assistant.subsystems.build.value_question", name: name), "type" => "text" }
      end

      def asking(questions)
        questions = AiAssistant::Assistant::Questions.sanitize(questions)
        return failed(I18n.t("ai_assistant.assistant.extraction_invalid")) if questions.empty?

        Result.new(status: :questions, questions: questions, needs_setup: [], errors: [])
      end

      # The flowchart pass's own failure text talks about flowcharts, which
      # only the platform owner sees.
      def unwritten(detail)
        failed(FlowchartVisibility.allowed?(@build.user) ? detail : I18n.t("ai_assistant.subsystems.build.processing_unwritten"))
      end

      def failed(error)
        Result.new(status: :failed, questions: [], needs_setup: [], errors: [error.to_s].reject(&:blank?))
      end
    end
  end
end
