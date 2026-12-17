# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Cross-field rules the flows schema cannot express. Returns plain English
    # problems that go back to the model so it can repair its flows; an empty
    # list means the flows can be built.
    class FlowCheck
      def self.call(flows:, brief:, existing: {}) = new(flows:, brief:, existing:).call

      def initialize(flows:, brief:, existing: {})
        @flows = flows
        @brief = brief
        @existing = existing
        @problems = []
      end

      def call
        check_objects
        check_journeys
        @problems.uniq
      end

      private

      def check_objects
        duplicates(@flows.objects.map { |row| row["name"].to_s.squish.downcase }).each { |name| add("Object #{name} is listed twice.") }
        add("Only one object can be the person.") if @flows.objects.count { |row| row["person"] == true } > 1
        @flows.objects.each do |object|
          check_status(object)
          check_lifecycle(object)
        end
      end

      def check_status(object)
        status = @flows.status(object) or return
        states = @flows.states(object)
        add("#{object['name']}: initial #{status['initial']} is not one of its states.") unless includes?(states, status["initial"])
      end

      # Only steps move a record, so a later state no step reaches is one no
      # record is ever in. An existing entity may be moved by other journeys.
      def check_lifecycle(object)
        status = @flows.status(object)
        return if status.nil? || object["entity_id"].present?

        reached = @flows.steps_on(object).flat_map { |_journey, step| [step["status_to"], step["paid_status"], *Array(step["status_choices"])] }
        @flows.states(object).each do |state|
          next if same?(state, status["initial"]) || includes?(reached, state)

          add("#{object['name']}: no step moves a record to #{state}. Add the step that does, or leave the state out and list what sets it under not_covered.")
        end
      end

      def check_journeys
        duplicates(@flows.journeys.map { |row| row["key"].to_s }).each { |key| add("Journey key #{key} is used twice.") }
        duplicates(@flows.journeys.map { |row| row["name"].to_s.squish.downcase }).each do |name|
          add("Journey name #{name} is used twice; name each journey after the task it gets done.")
        end
        @flows.journeys.each do |journey|
          check_audience(journey)
          check_start(journey)
          check_steps(journey)
          check_rows(journey)
        end
      end

      def check_audience(journey)
        label = "Journey #{journey['key']}"
        case @flows.audience(journey)
        when EntityAttributeAudience::MEMBER
          add("#{label}: member journeys need people who sign in; the brief says they never do.") unless @brief.logins?
          add("#{label}: member journeys need a person object.") unless @flows.person
        when EntityAttributeAudience::PUBLIC
          check_public_updates(journey, label)
          check_public_picks(journey, label)
          @flows.signup?(journey) ? check_signup(journey, label) : check_guest(journey, label)
        end
        add("#{label}: only public sign-up journeys continue to another journey.") if journey["continues_to"].present? && !@flows.signup?(journey)
      end

      def check_signup(journey, label)
        add("#{label}: a public journey whose first step creates the person signs them up, so the brief must allow sign-up.") unless @brief.signup?
        add("#{label}: a public journey never starts from an existing record.") if @flows.start(journey)
        check_signup_later_steps(journey, label)
        add("#{label}: a journey that takes a payment ends there, so it can't continue to another journey.") if @flows.pays?(journey) && journey["continues_to"].present?
        target = journey["continues_to"].presence or return
        continued = @flows.journey(target)
        return add("#{label}: continues_to #{target} is not a member journey.") unless continued && @flows.audience(continued) == EntityAttributeAudience::MEMBER

        add("#{label}: continues_to #{target} starts from an existing record, so a new member can't continue on it.") if @flows.start(continued)
      end

      # Later steps create records that belong to the person. Rows nested
      # under those records can't be public, and another person record isn't
      # what this sitting is for.
      def check_signup_later_steps(journey, label)
        @flows.steps(journey).drop(1).each do |step|
          key = "#{label} step #{step['key']}"
          if step["kind"] == "add"
            add("#{key}: later steps of a public sign-up journey may only create records that belong to the person; " \
                "they can't add rows, because rows under an owned record can't be public.")
          end
          object = @flows.object(step["object"])
          if @flows.person && same?(step["object"], @flows.person["name"])
            add("#{key}: later steps of a public sign-up journey create records that belong to the person, not another person record.")
          elsif object && reused_kind(object) && reused_kind(object) != :owned
            add("#{key}: existing #{object['name']} records don't belong to a person, so a public sign-up journey can't save them " \
                "after the person step; give these records their own object.")
          end
        end
      end

      def check_public_updates(journey, label)
        @flows.steps(journey).each do |step|
          next unless step["kind"] == "update"

          add("#{label} step #{step['key']}: visitors have no record of their own to change, so a public journey only creates records and adds rows.")
        end
      end

      def check_guest(journey, label)
        add("#{label}: a public journey never starts from an existing record.") if @flows.start(journey)
        @flows.steps(journey).each do |step|
          key = step["key"]
          if @flows.person && same?(step["object"], @flows.person["name"])
            add("#{label} step #{key}: visitors never sign in, so a public journey doesn't save the person; put the visitor's name and contact details on the record they submit.")
          end
          object = @flows.object(step["object"])
          if object && guest_cannot_save?(object)
            add("#{label} step #{key}: members own #{object['name']} records, so visitors can't save them on a public form; give visitors' records their own object.")
          end
        end
      end

      def check_public_picks(journey, label)
        @flows.steps(journey).each do |step|
          Array(step["fields"]).each do |field|
            named = @flows.object(field)
            next unless named && public_cannot_pick?(named)

            add("#{label} step #{step['key']}: visitors would see every #{named['name']} record in the #{field} list; a public step picks only records staff keep, such as a catalog.")
          end
        end
      end

      def check_start(journey)
        start = @flows.start(journey) or return
        object = @flows.object(start["object"])
        return add("Journey #{journey['key']}: start object #{start['object']} is not in objects.") unless object
        if object["person"] == true && @flows.audience(journey) == EntityAttributeAudience::MEMBER
          add("Journey #{journey['key']}: members change their own details on their profile, so a member journey can't start from the person object.")
        end

        Array(start["status_in"]).reject { |state| includes?(@flows.states(object), state) }.each do |state|
          add("Journey #{journey['key']}: #{state} is not a state of #{object['name']}.")
        end
      end

      def check_steps(journey)
        steps = @flows.steps(journey)
        duplicates(steps.map { |row| row["key"].to_s }).each { |key| add("Journey #{journey['key']}: step key #{key} is used twice.") }
        steps.each_with_index do |step, index|
          label = "Journey #{journey['key']} step #{step['key']}"
          add("#{label}: #{step['key']} is a reserved key.") if Flows::RESERVED_KEYS.include?(step["key"].to_s)
          object = @flows.object(step["object"])
          next add("#{label}: object #{step['object']} is not in objects.") unless object

          add("#{label}: the first step can't be optional.") if index.zero? && step["optional"] == true
          check_first_step(journey, step, label) if index.zero?
          check_fields(step, object, label)
          check_skip(journey, step, steps.first(index), label)
          check_source(journey, step, steps.first(index), object, label)
          check_status_moves(journey, step, object, label, steps.drop(index + 1))
        end
      end

      # Only a step that confirms or pays may ask for nothing, and then its
      # submit must still do something.
      def check_fields(step, object, label)
        if same?(step["label"], object["name"])
          add("#{label}: the label only repeats #{object['name']}; say what the person does on this page, such as #{object['name']} details.")
        end
        return if Array(step["fields"]).any?
        return add("#{label}: #{step['kind']} steps need at least one field people fill in.") unless step["kind"] == "update"
        return if %w[status_to paid_status processing].any? { |key| step[key].to_s.strip.present? }

        add("#{label}: it has no fields and changes nothing; give it fields, a status change, a payment or processing.")
      end

      # A record whose rows a later step adds keeps to its own fields: picking
      # the rows' records on it too makes the record its own first row.
      def check_rows(journey)
        steps = @flows.steps(journey)
        steps.each do |step|
          next unless step["kind"] == "add"

          parent = steps.find { |row| row["key"].to_s == step["parent"].to_s } or next
          picked = Array(parent["fields"]).select { |name| includes?(Array(step["fields"]), name) && @flows.object(name) }
          next if picked.empty?

          add("Journey #{journey['key']} step #{parent['key']} picks #{picked.join(', ')}, which the #{step['object']} rows of step #{step['key']} pick; " \
              "the #{parent['object']} step captures only the #{parent['object']}'s own fields.")
        end
      end

      def check_first_step(journey, step, label)
        if @flows.start(journey)
          add("#{label}: a journey with a start record begins by adding to or updating it.") if step["kind"] == "create"
        elsif step["kind"] != "create"
          add("#{label}: a journey without a start record begins with a create step.")
        end
      end

      def check_skip(journey, step, earlier, label)
        skip = step["skip"] or return
        return add("#{label}: the first step can't be skipped.") if earlier.empty?

        by = earlier.find { |row| row["key"].to_s == skip["by"].to_s }
        return add("#{label}: skip by #{skip['by']} is not an earlier step.") unless by

        add("#{label}: a public sign-up step can't decide which steps are skipped.") if @flows.signup?(journey)
      end

      def check_source(journey, step, earlier, object, label)
        reference = { "add" => "parent", "update" => "edits" }[step["kind"].to_s] or return
        key = step[reference].to_s
        return add("#{label}: #{step['kind']} steps need #{reference}.") if key.blank?

        known = (@flows.start(journey) ? [Flows::START] : []) + earlier.map { |row| row["key"].to_s }
        return add("#{label}: #{reference} #{key} is not the start record or an earlier step.") unless known.include?(key)

        source = @flows.source_object(journey, key)
        if step["kind"] == "update" && !same?(source&.dig("name"), object["name"])
          add("#{label}: it updates #{object['name']} but #{key} is a #{source&.dig('name')}.")
        elsif step["kind"] == "add" && same?(source&.dig("name"), object["name"])
          add("#{label}: rows can't belong to a record of the same object.")
        end
      end

      def check_status_moves(journey, step, object, label, later)
        states = @flows.states(object)
        moves = [step["status_to"], step["paid_status"], *Array(step["status_choices"])].map(&:to_s).reject(&:blank?)
        return add("#{label}: #{object['name']} has no status, so the step can't change it.") if moves.any? && states.empty?

        moves.reject { |state| includes?(states, state) }.each { |state| add("#{label}: #{state} is not a state of #{object['name']}.") }
        picks = Array(step["fields"]).any? { |name| @flows.status_field?(object, name) }
        add("#{label}: the status field is in fields, so list the states people may pick in status_choices.") if picks && Array(step["status_choices"]).empty?
        add("#{label}: status_choices need the status field in fields.") if !picks && Array(step["status_choices"]).any?
        add("#{label}: a step that takes a payment ends its journey.") if @flows.hands_off?(step) && later.any?
        add("#{label}: the person step of a public sign-up journey can't take a payment.") if @flows.hands_off?(step) && @flows.signup?(journey) && object["person"] == true
        add("#{label}: an add step can't take a payment: people may add another row, so it never ends the journey.") if @flows.hands_off?(step) && step["kind"] == "add"
      end

      def guest_cannot_save?(object)
        @flows.member_owned?(object) ||
          @flows.parents(object).any? { |parent| @flows.member_owned?(parent) } ||
          Pages::LaunchChecks::BLOCKED_PUBLIC_KINDS.include?(reused_kind(object))
      end

      def public_cannot_pick?(object)
        !@flows.staff_kept?(object) ||
          Pages::LaunchChecks::RESTRICTED_REFERENCE_KINDS.include?(reused_kind(object)) ||
          visitor_written?(object)
      end

      def reused_kind(object)
        kind = fact(object, :kind)
        kind&.to_sym
      end

      def visitor_written?(object) = fact(object, :visitor_written) == true

      def fact(object, key)
        id = object["entity_id"]
        return if id.nil?

        row = @existing[id] || @existing[id.to_i] || @existing[id.to_s]
        row&.[](key) || row&.[](key.to_s)
      end

      def includes?(states, state) = states.any? { |candidate| same?(candidate, state) }
      def same?(left, right) = Flows.same?(left, right)
      def duplicates(list) = list.tally.select { |_value, count| count > 1 }.keys
      def add(message) = @problems << message
    end
  end
end
