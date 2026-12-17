# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Turns one journey of a build's flows into launched pages and a draft
    # journey, once the entities exist:
    # - a start record becomes a record step (with its status condition),
    #   and staff creating the person's account opens with a user step;
    # - create steps get a create page, add steps a repeatable page locking
    #   the parent record in, update steps a page editing the record an
    #   earlier step holds; each page shows the step's fields plus whatever
    #   else a new record requires and has no default for (so a status
    #   starts at its initial state), without the member's owner reference;
    # - a status the step lets the person pick offers only its choices;
    # - a step with a skip rule is one an earlier step's processing may leave
    #   out (the processing itself carries the rule, ProcessingBrief);
    # - an update step that only confirms or takes a payment gets a page
    #   headed by the step's label, with no fields;
    # - a public sign-up journey's first page carries the account fields and
    #   the sign-up processing; later create steps lock the owner reference
    #   from the person step and use the default processing. A two-step
    #   sign-up's second page is also visible to members. A paying journey
    #   finishes on the paid record; otherwise a sign-up finishes on the
    #   member journey it continues to. Guest public pages are plain create
    #   pages.
    # A key another domain's journey already has is prefixed with this
    # domain's name, so start addresses stay readable; the journey's pages
    # are named after the key it gets. Journeys line up in the flows' order,
    # after the ones the domain already had.
    # Runs under the customer lock in one transaction, so a failure leaves no
    # stray pages.
    class AssembleJourney
      Result = Struct.new(:ok, :journey, :pages, :first_action_key, :errors, keyword_init: true)
      RECORD = "record"
      USER = "user"
      FINISH = "finish"
      KINDS = { "create" => "create", "add" => "relate", "update" => "update" }.freeze
      PUBLIC = EntityAttributeAudience::PUBLIC
      MEMBER = EntityAttributeAudience::MEMBER
      ADMIN = EntityAttributeAudience::ADMIN
      # Flows journey keys are at most 40 characters; room is left for a
      # step key and a numbering suffix within PageVisibility::ACTION_KEY.
      KEY_LENGTH = 40
      PAGE_KEY_LENGTH = 59

      def self.call(...) = new(...).call

      # +entities+: { object name => { "id" } }; +built+: the rows of the
      # journeys this build already assembled, by key.
      def initialize(customer:, domain:, flows:, brief:, journey:, entities:, built:)
        @customer = customer
        @domain = domain
        @flows = flows
        @brief = brief
        @journey = journey
        @entities = entities
        @built = built
        @errors = []
        @pages = {}
        @factory = Journeys::PageFactory.new(customer: customer, errors: @errors)
      end

      def call
        Current.set(customer: @customer, shared_resources_mode: false) do
          result = nil
          @customer.with_lock(requires_new: true) do
            result = assemble
            raise ActiveRecord::Rollback unless result.ok
          end
          result
        end
      end

      private

      def audience = @flows.audience(@journey)
      def steps = @flows.steps(@journey)
      def start = @flows.start(@journey)

      def assemble
        rows = page_rows
        return failed unless rows

        definition = { "steps" => [*opening, *rows, finish(rows)] }
        journey = Journey.create!(
          customer: @customer, entity_domain: @domain, status: :draft, visible_audiences: [audience],
          key: journey_key, name: @journey["name"].to_s.first(120), position: position,
          description: @journey["description"].to_s.squish.presence, definition: definition.to_json
        )
        Result.new(ok: true, journey: journey, pages: @pages, first_action_key: rows.first["action_key"], errors: [])
      rescue ActiveRecord::RecordInvalid => e
        @errors.concat(e.record.errors.full_messages)
        failed
      end

      def opening
        if start
          [{ "key" => RECORD, "kind" => "record", "entity_id" => entity_for(start["object"]).id.to_s, "when" => start_condition }.compact]
        elsif staff_account?
          [{ "key" => USER, "kind" => "user" }]
        else
          []
        end
      end

      # Staff create the account first when the journey adds a person who signs in.
      def staff_account?
        audience == ADMIN && @brief.staff_accounts? && Flows.same?(steps.first&.dig("object"), @flows.person&.dig("name"))
      end

      def start_condition
        object = @flows.object(start["object"])
        listed = Array(start["status_in"])
        return if listed.empty? || @flows.status(object).nil?

        attribute = attribute_of(entity_for(object["name"]), @flows.status(object)["field"])
        return unless attribute

        { "field" => attribute["name_slug"], "in" => listed.filter_map { |state| option_value(attribute, state) } }
      end

      # nil as soon as one step's page can't be built.
      def page_rows
        steps.each_with_index.map do |step, index|
          page = page_for(step, index, last: index == steps.size - 1)
          return unless page

          @pages[step["key"].to_s] = page.id
          row(step, page)
        end
      end

      def row(step, page)
        row = { "key" => step["key"], "kind" => KINDS.fetch(step["kind"]), "action_key" => page.action_key, "label" => step["label"].to_s.first(80) }
        row["optional"] = true if step["optional"] == true
        row["conditional"] = true if step["skip"].is_a?(Hash)
        case step["kind"]
        when "add" then row.merge("inputs" => { page.page_inputs.first["field"] => source_key(step["parent"]) }, "repeat" => true)
        when "update" then row.merge("record" => source_key(step["edits"]))
        else
          input = page.page_inputs.first
          input ? row.merge("inputs" => { input["field"] => steps.first["key"] }) : row
        end
      end

      def source_key(key) = key.to_s == Flows::START ? RECORD : key.to_s

      def page_for(step, index, last:)
        entity = entity_for(step["object"])
        signup = index.zero? && @flows.signup?(@journey) ? signup_flowchart : nil
        return if index.zero? && @flows.signup?(@journey) && signup.nil?

        inputs = locked_inputs(step, index, entity)
        if (step["kind"] == "add" || signup_owned_create?(index, step)) && inputs.empty?
          @errors << I18n.t("ai_assistant.subsystems.build.link_missing", name: step["label"])
          return
        end

        only = kept(step, entity, inputs)
        return if @flows.public?(@journey) && refuse_visitor_lists?(entity, only - inputs.map { |input| input["field"].to_s })

        @factory.create(
          entity, "#{journey_key}_#{step['key']}".first(PAGE_KEY_LENGTH).delete_suffix("_"), page_audience(index),
          name: "#{@journey['name']}: #{step['label']}", inputs: inputs, drop: drops(entity), only: only,
          modes: step["kind"] == "update" ? %w[update] : %w[create], signup: signup,
          success_message: last ? @journey["finish_message"].presence : nil,
          heading: only.empty? ? step["label"].to_s.squish.presence : nil, choices: status_choices(step, entity),
          presentation: presentation_for(step, entity)
        )
      end

      def presentation_for(step, entity)
        raw = step["presentation"].is_a?(Hash) ? step["presentation"] : {}
        hints = Array(raw["field_hints"]).grep(Hash).filter_map do |hint|
          name = hint["field"].to_s
          next if name.blank?

          slug = attribute_of(entity, name)&.dig("name_slug").presence || EntityEntry.attribute_slug_for(name)
          hint.merge("field" => slug.to_s)
        end
        {
          "skeleton" => PageSkeletons::AUTO,
          "eyebrow" => @journey["name"].to_s,
          "title" => step["label"].to_s,
          "subtitle" => raw["subtitle"],
          "highlights" => raw["highlights"],
          "note" => raw["note"],
          "field_hints" => hints
        }
      end

      def status_choices(step, entity)
        status = @flows.status(@flows.object(step["object"]))
        picks = Array(step["status_choices"])
        return {} if status.nil? || picks.empty?

        attribute = attribute_of(entity, status["field"]) or return {}
        { attribute["name_slug"].to_s => picks.filter_map { |state| option_value(attribute, state) } }
      end

      def signup_flowchart
        Flowcharts::SignUpPageFlowchart.for_customer(@customer).tap do |flowchart|
          @errors << I18n.t("journeys.generate.signup_unavailable") unless flowchart
        end
      end

      # The rows' reference to the record an earlier step (or the start) holds.
      def parent_input(step, entity)
        parent_object = @flows.source_object(@journey, step["parent"]) or return
        parent = entity_for(parent_object["name"])
        attribute = references(entity, parent).min_by { |row| row["owner"] == true ? 1 : 0 } or return
        { "field" => attribute["name_slug"], "entity_id" => parent.id.to_s }
      end

      def references(entity, parent)
        schema(entity).select do |attribute|
          config = attribute["config"].is_a?(Hash) ? attribute["config"] : {}
          config["entity_id"].present? && config["entity_id"].to_s == parent.id.to_s
        end
      end

      def locked_inputs(step, index, entity)
        case
        when step["kind"] == "add" then [parent_input(step, entity)].compact
        when signup_owned_create?(index, step) then [owner_input(entity)].compact
        else []
        end
      end

      # Signed-in members skip the person step and open the second page as members.
      def page_audience(index)
        return [PUBLIC, MEMBER] if index == 1 && @flows.signup?(@journey) && steps.size == 2

        audience
      end

      def signup_owned_create?(index, step)
        index.positive? && step["kind"] == "create" && @flows.signup?(@journey)
      end

      def owner_input(entity)
        owner = People::Ownership.owner_reference(entity) or return
        { "field" => owner.slug.to_s, "entity_id" => owner.person_entity_id.to_s }
      end

      # A member's record names them through the owner reference the submit fills in;
      # a public owned page locks that field from the person step instead of typing it.
      def drops(entity)
        return [] unless audience == EntityAttributeAudience::MEMBER || @flows.signup?(@journey)

        [People::Ownership.owner_reference(entity)&.slug].compact.map(&:to_s)
      end

      # A public dropdown of visitor-written or member records lists every row;
      # locked inputs are filled from an earlier step and never listed.
      def refuse_visitor_lists?(entity, slugs)
        schema(entity).each do |attribute|
          next unless slugs.include?(attribute["name_slug"].to_s)

          target_id = reference_target_id(attribute)
          next if target_id.blank?

          target = Entity.where(customer_id: [@customer.id, nil]).find_by(id: target_id)
          next unless target
          next unless visitor_written?(target) || unkept_object?(target)

          @errors << I18n.t("journeys.generate.public_lists_records", form: @journey["name"],
                                                                     records: target.display_label.presence || target.name)
          return true
        end
        false
      end

      def reference_target_id(attribute)
        return unless attribute.is_a?(Hash)

        target =
          if attribute["type"] == Entity::ENTITY_REFERENCE_TYPE
            attribute["entity_id"]
          elsif Entities::ReferenceLabels.reference?(attribute)
            attribute.dig("config", "entity_id")
          end
        target.presence
      end

      def visitor_written?(entity)
        Page.where(customer_id: @customer.id).launched.for_entity(entity.id).for_audience(PUBLIC).exists?
      end

      def unkept_object?(entity)
        name = @entities.find { |_object, row| row["id"].to_s == entity.id.to_s }&.first
        object = name && @flows.object(name)
        object && !@flows.staff_kept?(object)
      end

      # The step's fields, the locked input, and on a new record every other
      # field this audience must fill in. A new record starts what the page
      # leaves off at its default, so a required field with one (a status at
      # its initial state) is asked for only when the step names it.
      def kept(step, entity, inputs)
        named = Array(step["fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        required = step["kind"] == "update" ? [] : required_slugs(entity, step)
        (inputs.map { |input| input["field"] } + named + required).map(&:to_s).uniq - drops(entity)
      end

      def required_slugs(entity, step)
        system = Array(step["system_fields"]).filter_map { |name| attribute_of(entity, name)&.dig("name_slug") }
        defaulted = Entities::AttributeDefaults.call(entity, schema(entity).map { |attribute| attribute["name_slug"] }).compact_blank.keys
        schema(entity).filter_map do |attribute|
          next unless Array(attribute["validators"]).any? { |validator| validator.is_a?(Hash) && validator["type"] == "presence" }
          next unless EntityAttributeAudience.editable_by?(attribute, audience)

          slug = attribute["name_slug"]
          slug unless system.include?(slug) || defaulted.include?(slug.to_s) || attribute["owner"] == true
        end
      end

      # After the domain's journeys from before this build, in the flows' order.
      def position
        built = @built.values.filter_map { |row| row["id"] if row.is_a?(Hash) }
        before = Journey.where(customer_id: @customer.id, entity_domain_id: @domain.id).where.not(id: built).maximum(:position).to_i
        before + @flows.journeys.index { |row| row["key"].to_s == @journey["key"].to_s }.to_i + 1
      end

      def finish(rows)
        if @flows.signup?(@journey) && @flows.pays?(@journey)
          holder = steps.find { |step| @flows.hands_off?(step) }&.fetch("key") || first_create_key(rows)
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "record", "step" => holder } }
        end
        if @flows.signup?(@journey) && (follow = @built.dig(@journey["continues_to"].to_s, "first_action_key"))
          return { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "page", "action_key" => follow } }
        end

        holder = start ? RECORD : first_create_key(rows)
        { "key" => FINISH, "kind" => "finish", "target" => { "kind" => "record", "step" => holder } }
      end

      def first_create_key(rows) = rows.find { |row| row["kind"] == "create" }&.dig("key")

      def entity_for(name)
        id = @entities.find { |object, _row| Flows.same?(object, name) }&.last&.dig("id")
        Entity.where(customer_id: [@customer.id, nil]).find(id)
      end

      def schema(entity) = Array(entity.property_schema_json).grep(Hash)
      def attribute_of(entity, name) = Flows.attribute(schema(entity), name)

      def option_value(attribute, state)
        option = Array(attribute.dig("config", "options")).grep(Hash).find { |row| [row["value"], row["label"]].any? { |text| Flows.same?(text, state) } }
        option && Entities::Lifecycle.option_value(option)
      end

      def journey_key
        @journey_key ||= begin
          base = @journey["key"].to_s
          owner = Journey.where(customer_id: @customer.id).find_by(key: base)
          base = domain_key(base) if owner && owner.entity_domain_id != @domain.id
          unique_key(base)
        end
      end

      def domain_key(base)
        room = KEY_LENGTH - base.size - 1
        prefix = room.positive? ? SectionSlug.for(@domain.name).first(room).delete_suffix("_") : ""
        prefix.match?(/\A[a-z][a-z0-9_]{2,}\z/) ? "#{prefix}_#{base}" : base
      end

      def unique_key(base)
        (1..).lazy.map { |attempt| attempt == 1 ? base : "#{base}_#{attempt}" }.find { |key| !Journey.where(customer_id: @customer.id).exists?(key: key) }
      end

      def failed = Result.new(ok: false, pages: {}, errors: @errors.uniq.presence || [I18n.t("ai_assistant.subsystems.build.page_missing")])
    end
  end
end
