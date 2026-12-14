# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Runs a sub-system build from its stored stage:
    # - domain: reuses the brief's business area, or creates it with the page
    #   skeleton that best fits the brief (ChooseSkeleton), designing the
    #   flows meanwhile;
    # - journeys: the model designs the business flows from the brief
    #   (AuthorFlows), and may ask the admin once;
    # - review: the platform owner approves the flows, or says what to
    #   change, before anything is built (tenant admins skip it);
    # - entities: the model designs the entities the flows need
    #   (AuthorEntities);
    # - pages: every journey's pages and draft journey (AssembleJourney);
    # - processing / binding: writes the processing each step needs, a few
    #   steps at once, and sets its page to use it;
    # - launch / report: launches what is ready and reports in the
    #   conversation.
    # Results are saved after every item, so a resumed or re-run build skips
    # what is done. It pauses with questions when it needs the admin and stops
    # as soon as the build is cancelled.
    class Build
      LOG_TAG = "[ai_assistant.subsystem_build]"
      STAGES = AiAssistant::SubsystemBuild::STAGES
      NEED_BUDGET = 4
      # A need spends nearly all its time waiting on the vendor. Each thread
      # holds a database connection while it queries; the pool in
      # config/database.yml leaves room for them.
      PARALLEL_NEEDS = 6
      DONE = %w[created skipped failed].freeze
      RETRY_WAITS = [15.seconds, 1.minute, 3.minutes].freeze

      def self.call(...) = new(...).call

      # +chat+: the completion callable for every model call; a
      # ProviderClient per call when nil.
      def initialize(build:, chat: nil)
        @build = build
        @chat = chat
        @results = build.results_json.deep_dup
        # Held for every write while needs run on several threads: SQLite
        # takes one write at a time, and a checkpoint saves every need's state.
        @lock = Monitor.new
      end

      def call
        return unless @build.running?
        return stop!("unauthorized") unless allowed?

        STAGES.drop(STAGES.index(@build.stage)).each do |stage|
          return unless checkpoint!(stage: stage)
          return if send(:"run_#{stage}") == :halt

          @results.delete("provider_retries")
        end
      rescue ModelCall::Stopped
        nil
      rescue ModelCall::Unavailable => e
        retry_later(e)
      rescue ModelCall::Rejected
        stop!("provider_rejected")
      rescue StandardError => e
        Rails.logger.error("#{LOG_TAG} build=#{@build.id} failed: #{e.class}: #{e.message}")
        stop!("unexpected")
      end

      private

      def run_domain
        return if domain

        found = EntityDomain.find_by_name(customer.id, brief.domain_name) || create_domain
        return stop!("domain_failed") unless found

        @results["domain_id"] = found.id
        nil
      end

      # Choosing the skeleton and designing the flows are independent model
      # calls, so they run together; run_journeys takes the flows, or raises
      # the vendor error they ended in. The skeleton is chosen before taking
      # the lock, so by the time it is held the domain may exist and the
      # skeleton may have been archived.
      def create_domain
        skeleton = nil
        load_shared_records
        Fanout.call(%i[skeleton flows], threads: 2) do |task|
          if task == :skeleton
            skeleton = ChooseSkeleton.call(build: @build, chat: chat(ChooseSkeleton::ATTEMPTS))
          else
            @designed_flows = begin
              design_flows
            rescue ModelCall::Unavailable, ModelCall::Rejected => e
              e
            end
          end
          true
        end
        customer.with_lock do
          EntityDomain.find_by_name(customer.id, brief.domain_name) || save_domain(skeleton)
        end
      end

      def save_domain(skeleton)
        skeleton = nil unless skeleton && PageSkeleton.active.exists?(key: skeleton)
        result = EntityDomains::Activities::Save.call(
          domain: EntityDomain.new(customer_id: customer.id), customer_id: customer.id,
          params: { "name" => brief.domain_name, "description" => brief.domain_description.presence, "page_skeleton_key" => skeleton }.compact
        )
        result.model if result.success?
      end

      def run_journeys
        return if @results["flows"].is_a?(Hash)

        result = @designed_flows || design_flows
        raise result if result.is_a?(Exception)

        case result.status
        when :flows then @results["flows"] = result.flows
        when :questions
          @results["flows_asked"] = true
          pause!(result.questions)
        else stop!("flows_failed", errors: owner_view? ? result.errors : [])
        end
      end

      def design_flows = AuthorFlows.call(build: @build, chat: chat(AuthorFlows::ATTEMPTS), may_ask: @results["flows_asked"] != true)

      def run_review
        review = @results["review"] ||= {}
        return if review["status"] == "approved" || !Review.required?(@build)
        return ask_review(review) unless review["status"] == "asked"

        reply = AnswerHistory.replies(@build, 1).last&.last
        return ask_review(review) unless reply && Array(@build.answers).size > review["answers"].to_i

        if Review.approved?(reply.body)
          review.replace("status" => "approved")
          nil
        elsif Review.feedback(reply.body).casecmp?(Review.t("change"))
          ask_review(review)
        else
          revise(review, Review.feedback(reply.body))
        end
      end

      # A typed reply that approves the flows as they are goes ahead; any other
      # redesigns them and asks again.
      def revise(review, feedback)
        result = AuthorFlows.call(build: @build, chat: chat(AuthorFlows::ATTEMPTS), may_ask: false, feedback: feedback, previous: @results["flows"])
        case result.status
        when :approved
          review.replace("status" => "approved")
          nil
        when :flows
          @results["flows"] = result.flows
          ask_review(review)
        else stop!("flows_failed", errors: owner_view? ? result.errors : [])
        end
      end

      def ask_review(review)
        review.replace("status" => "asked", "answers" => Array(@build.answers).size)
        pause!([Review.question], intro: Review.summary(flows, name: @build.name))
      end

      def run_entities
        return if @results["entities"].is_a?(Hash)

        blockers = preflight.blockers.map(&:message)
        return stop!("preflight", errors: blockers) if blockers.any?

        result = AuthorEntities.call(build: @build, flows: flows, chat: chat(AuthorEntities::ATTEMPTS))
        return stop!("entities", errors: result.errors + (owner_view? ? result.problems : [])) unless result.ok

        @results["entities"] = result.entities
        nil
      end

      def preflight
        known = Entity.where(customer_id: [customer.id, nil]).non_bridge.where(id: flows.objects.filter_map { |object| object["entity_id"] }).pluck(:id)
        fresh = flows.objects.count { |object| !known.include?(object["entity_id"]) }
        Preflight.call(customer: customer,
                       plan: Preflight::Plan.new(entities: fresh, pages: flows.page_count, logins: brief.logins?, signup: brief.signup?))
      end

      def run_pages
        flows.build_order.each do |journey|
          next if journeys.key?(journey["key"])

          return :halt unless recorded { journeys[journey["key"]] = assemble(journey) }
        end
        @results["needs"] ||= ProcessingBrief.needs(flows: flows, brief: brief, entities: @results["entities"])
        nil
      end

      def assemble(journey)
        result = AssembleJourney.call(customer: customer, domain: domain, flows: flows, brief: brief, journey: journey,
                                      entities: @results["entities"], built: journeys)
        return { "name" => journey["name"], "errors" => result.errors } unless result.ok

        { "id" => result.journey.id, "name" => result.journey.name, "pages" => result.pages, "first_action_key" => result.first_action_key }
      end

      # Each need writes its own page's processing from the flows, never from
      # another need's, so several are written at once. Questions keep the
      # needs' order whichever finishes first.
      def run_processing
        asked = {}
        pending = needs.each_with_index.filter_map do |need, index|
          state = processing[need["name"]] ||= {}
          [need, state, index] unless DONE.include?(state["status"])
        end
        load_shared_records
        finished = Fanout.call(pending, threads: PARALLEL_NEEDS) do |need, state, index|
          questions = author(need, state)
          @lock.synchronize { asked[index] = questions }
          checkpoint!
        end
        return :halt unless finished

        questions = asked.sort.flat_map(&:last)
        pause!(questions) if questions.any?
      rescue ModelCall::Unavailable
        questions = asked.sort.flat_map(&:last)
        raise if questions.empty?

        # A need marked asking whose questions were never posted would count
        # as asked twice on a retry, so post them; the failed need runs again
        # once the admin answers.
        pause!(questions)
      end

      # Loaded before any Fanout threads start, so they only read them.
      def load_shared_records
        [conversation.customer, conversation.user, customer, @build.user]
      end

      def run_binding
        needs.each do |need|
          state = processing.fetch(need["name"], {})
          next unless state["status"] == "created" && !state.key?("bound")

          bind(need, state)
          return :halt unless checkpoint!
        end
        nil
      end

      def run_launch
        journeys.each do |key, row|
          next if row["id"].nil? || launches.key?(key)

          launches[key] = launch(key, row)
          return :halt unless checkpoint!
        end
        nil
      end

      def run_report
        message = nil
        @build.transaction do
          next unless finish!("finished")

          message = post(Report.new(build: @build, results: @results).body)
        end
        after_post(message) if message
        :halt
      end

      def customer = @build.customer
      def conversation = @build.conversation
      def brief = @build.brief
      def flows = Flows.new(@results["flows"])
      def needs = Array(@results["needs"])
      def journeys = @results["journeys"] ||= {}
      def processing = @results["processing"] ||= {}
      def launches = @results["launch"] ||= {}

      def domain
        @results["domain_id"] && EntityDomain.for_customer(customer.id).find_by(id: @results["domain_id"])
      end

      def allowed?
        user = @build.user
        return false unless user&.active?
        return false unless user.platform_owner? || (user.admin? && user.customer_id == customer.id)

        FeatureModules::Module.enabled?(key: AiAssistant::Activities::Preflight::MODULE_KEY, customer_id: customer.id) &&
          AiAssistant::ProviderSettings.active_for(:generation).present?
      end

      # The detailed binding reasons name flowcharts and their steps, which
      # only the platform owner sees.
      def owner_view? = FlowchartVisibility.allowed?(@build.user)

      # The questions the need asks the admin now, if any.
      def author(need, state)
        page = target_page(need)
        unless page
          settle(state, "status" => "failed", "errors" => [I18n.t("ai_assistant.subsystems.build.page_missing")])
          return []
        end

        result = AuthorProcessing.call(build: @build, need: need, page: page, chat: chat(NEED_BUDGET), written_id: state["flowchart_id"],
                                       write_lock: @lock, on_write: ->(id) { written!(state, id) })
        case result.status
        when :created
          settle(state, "status" => "created", "flowchart_id" => result.flowchart.id, "page" => page.name, "needs_setup" => result.needs_setup)
        when :questions
          return asked(need, state, result.questions)
        else
          settle(state, "status" => "failed", "page" => page.name, "errors" => result.errors)
        end
        []
      end

      def settle(state, values) = @lock.synchronize { state.replace(values) }

      # Recorded in the transaction that writes the need's processing, so a
      # re-run after a worker died right after the write rewrites that
      # flowchart in place.
      def written!(state, id)
        @lock.synchronize do
          state["flowchart_id"] = id
          checkpoint!
        end
      end

      # One round of questions per need: asking again after the admin
      # answered leaves it out rather than looping.
      def asked(need, state, asked_now)
        if state["status"] == "asking"
          settle(state, "status" => "skipped", "missing" => asked_now.map { |question| question["prompt"] })
          return []
        end

        settle(state, "status" => "asking")
        asked_now.map do |question|
          question.merge("prompt" => I18n.t("ai_assistant.subsystems.build.question_prompt", name: need["name"], prompt: question["prompt"]))
        end
      end

      def bind(need, state)
        page = target_page(need)
        flowchart = Flowchart.find_by(customer_id: customer.id, id: state["flowchart_id"])
        unless page && flowchart
          return state.merge!("bound" => false, "errors" => [I18n.t("ai_assistant.subsystems.build.page_missing")])
        end

        result = customer.with_lock { Pages::Activities::BindFlowchart.call(page: page, flowchart_id: flowchart.id) }
        state.merge!("bound" => result.ok, "page" => page.name)
        state["errors"] = owner_view? ? result.errors : result.reasons unless result.ok
      end

      def launch(key, row)
        journey = Journey.for_customer(customer.id).find_by(id: row["id"])
        return { "status" => "draft", "blockers" => [I18n.t("ai_assistant.subsystems.build.journey_unavailable")] } unless journey
        return { "status" => "live" } if journey.launched?

        blockers = launch_blockers(key)
        return { "status" => "draft", "blockers" => blockers } if blockers.any?

        result = customer.with_lock { Journeys::Activities::Launch.call(journey: journey) }
        result.ok ? { "status" => "launched" } : { "status" => "draft", "blockers" => Array(result.errors) }
      end

      def launch_blockers(key)
        waiting = needs.select { |need| need["journey"] == key && processing.dig(need["name"], "bound") != true }
        return [I18n.t("ai_assistant.subsystems.build.waiting_processing", names: waiting.map { |need| need["name"] }.join(", "))] if waiting.any?
        return [I18n.t("operations.journeys.sign_up_disabled")] if flows.public?(flows.journey(key)) && !signup_enabled?

        []
      end

      def signup_enabled? = Authentication::Settings.for(customer.id).signup_enabled?

      def target_page(need)
        id = journeys.dig(need["journey"], "pages", need["step"].to_s)
        page = id && Page.find_by(customer_id: customer.id, id: id)
        page if page && page.entity_id == need["entity_id"]
      end

      def chat(budget)
        vendor = @chat || AiAssistant::Assistant::ProviderClient.new(
          settings: AiAssistant::ProviderSettings.active_for(:generation), conversation: conversation, budget: budget
        ).method(:chat)
        ModelCall.new(chat: vendor, alive: -> { checkpoint! })
      end

      # The build stays running at its stage, so the job resumes from the
      # checkpoint; the count starts again at each stage.
      def retry_later(error)
        tries = @results["provider_retries"].to_i
        Rails.logger.warn("#{LOG_TAG} build=#{@build.id} provider unavailable: #{error.class}: #{error.message}")
        return stop!("provider_unavailable") if tries >= RETRY_WAITS.size

        @results["provider_retries"] = tries + 1
        AiAssistant::SubsystemBuildJob.set(wait: RETRY_WAITS[tries]).perform_later(@build.id) if checkpoint!
        :halt
      end

      # An item's writes commit with the checkpoint recording them, so a
      # worker that dies in between leaves nothing a re-run doesn't know of.
      def recorded
        AiAssistant::SubsystemBuild.transaction do
          yield
          checkpoint! || raise(ActiveRecord::Rollback)
        end
      end

      # Every write is conditional on the build still running, so a cancel
      # that lands between two items is never overwritten.
      def checkpoint!(stage: @build.stage)
        @lock.synchronize do
          changed = AiAssistant::SubsystemBuild.unscoped.where(id: @build.id, status: "running")
                                               .update_all(stage: stage, results: @results, updated_at: Time.current)
          mirror(stage: stage, results: @results)
          changed == 1
        end
      end

      def finish!(status, questions: [])
        changed = AiAssistant::SubsystemBuild.unscoped.where(id: @build.id, status: "running")
                                             .update_all(status: status, questions: questions, results: @results, updated_at: Time.current)
        mirror(status: status, questions: questions, results: @results)
        changed == 1
      end

      # Keeps the loaded record equal to the row without marking it dirty, so
      # a later save of it doesn't skip or replay these columns.
      def mirror(**attributes)
        @build.assign_attributes(attributes.transform_values(&:deep_dup))
        @build.clear_attribute_changes(attributes.keys)
      end

      def pause!(questions, intro: nil)
        questions = AiAssistant::Assistant::Questions.sanitize(questions)
        message = nil
        @build.transaction do
          next unless finish!("waiting_for_answers", questions: questions)

          body = AiAssistant::Assistant::Markdown.paragraphs(intro, I18n.t("ai_assistant.subsystems.build.questions_intro", name: @build.name))
          message = post(body, "questions" => questions)
        end
        after_post(message) if message
        :halt
      end

      def stop!(reason, errors: [])
        @results["error"] = reason
        @results["errors"] = errors if errors.any?
        message = nil
        @build.transaction do
          next unless finish!("failed")

          message = post(AiAssistant::Assistant::Markdown.paragraphs(I18n.t("ai_assistant.subsystems.build.#{reason}", name: @build.name),
                                                                     errors.map { |error| "- #{error}" }.join("\n")))
        end
        after_post(message) if message
        :halt
      end

      def post(body, metadata = {}) = Messages.post(@build, body, metadata)

      # Earlier build messages show the build's state and a Cancel button, so
      # they are re-rendered once it changes.
      def after_post(message) = Messages.broadcast(@build, message)
    end
  end
end
