# frozen_string_literal: true

module AiAssistant
  module Assistant
    # `@` mentions of existing artifacts in a chat message.
    #
    # Typing "@Invoice add a due date" names the subject of the turn outright,
    # which removes the round of "which entity did you mean?" that an
    # unqualified request otherwise costs.
    #
    # Names contain spaces ("Purchase Order"), so there is no delimiter that
    # could close a mention reliably. Instead the tenant's own artifact names
    # ARE the grammar: after each `@`, the longest catalog name the text starts
    # with wins. That keeps the message readable, works whether the admin
    # picked from the menu or typed it by hand, and cannot resolve to anything
    # the tenant does not already own.
    #
    # Names are not unique, so a name only finds its record when the composer
    # sent the id the admin picked from the menu with it, or when exactly one
    # record of that kind has the name. A name several records share and the
    # admin typed by hand resolves to none of them.
    #
    # One service backs both directions — the composer's suggestion list and
    # the prompt's resolution — so the menu can never offer something the
    # parser would then fail to recognise.
    class Mentions
      SIGIL = "@"
      MAX_PICKS = 20

      # Mentionable kinds, in menu order. Mentions belong to the owner's builder
      # chat (Capabilities#builder?), and flowcharts additionally need
      # FlowchartVisibility.allowed?(viewer); Mentions.kinds_for applies both.
      MODELS = {
        "entity" => ->(customer_id) { Entity.where(customer_id: customer_id).non_bridge.by_name },
        "flowchart" => ->(customer_id) { Flowchart.where(customer_id: customer_id).by_name }
      }.freeze

      # A mention cannot run past the end of a word: "@Student" must not match
      # inside "@Students". The test is deliberately ASCII — Chinese runs
      # words together, so a following CJK character ends the name ("@发票加字段"
      # is a mention of 发票) while a following latin letter, digit or
      # underscore does not.
      NAME_BOUNDARY = /\A([^A-Za-z0-9_]|\z)/

      Candidate = Struct.new(:kind, :id, :name, :label, keyword_init: true) do
        def as_json(*) = { "kind" => kind, "id" => id, "name" => name, "label" => label }
      end

      Mention = Struct.new(:kind, :record, keyword_init: true) do
        def name = record.name
        def id = record.id
      end

      class << self
        # Everything in this tenant the composer may offer.
        def candidates(customer_id:, viewer: nil)
          records_by_kind(customer_id: customer_id, viewer: viewer).flat_map do |kind, records|
            records.map { |record| Candidate.new(kind: kind, id: record.id, name: record.name, label: label_for(record)) }
          end
        end

        def kinds_for(viewer:)
          return [] unless Capabilities.for(viewer).builder?

          MODELS.keys.reject { |kind| kind == "flowchart" && !FlowchartVisibility.allowed?(viewer) }
        end

        # The picks the composer sent with a message, as stored in its
        # metadata: at most MAX_PICKS `{ "kind", "id" }` rows of known kinds.
        def sanitize_picks(raw)
          raw = JSON.parse(raw) if raw.is_a?(String)
          Array(raw).filter_map do |row|
            next unless row.is_a?(Hash)

            row = row.stringify_keys
            id = Integer(row["id"].to_s, 10, exception: false)
            { "kind" => row["kind"].to_s, "id" => id } if MODELS.key?(row["kind"].to_s) && id&.positive?
          end.uniq.first(MAX_PICKS)
        rescue JSON::ParserError
          []
        end

        # Artifacts a user message names, with the picks stored on it.
        def for_message(message, customer_id:, viewer: nil)
          resolve(
            body: message&.body,
            picked: message&.metadata_json&.fetch("mentions", nil),
            customer_id: customer_id,
            viewer: viewer
          )
        end

        # Artifacts named in `body`, in the order they appear, without repeats.
        # An unrecognised `@word` is simply prose and is left alone. `picked`
        # holds the `{ "kind", "id" }` rows the admin chose from the menu.
        def resolve(body:, customer_id:, viewer: nil, picked: [])
          text = body.to_s
          return [] unless text.include?(SIGIL)

          index = index_by_name(customer_id: customer_id, viewer: viewer)
          return [] if index.empty?

          picks = sanitize_picks(picked).map { |row| [row["kind"], row["id"]] }
          matched_names(text, index.keys).flat_map { |key| chosen(index.fetch(key), picks) }
        end

        private

        # The records the admin picked under this name; failing that, each
        # kind's record when it is the only one of its kind with the name.
        def chosen(mentions, picks)
          picked = mentions.select { |mention| picks.include?([mention.kind, mention.id]) }
          return picked if picked.any?

          mentions.group_by(&:kind).values.select(&:one?).flatten
        end

        def records_by_kind(customer_id:, viewer: nil)
          kinds_for(viewer: viewer).index_with { |kind| MODELS.fetch(kind).call(customer_id).to_a }
        end

        def index_by_name(customer_id:, viewer: nil)
          records_by_kind(customer_id: customer_id, viewer: viewer).each_with_object({}) do |(kind, records), index|
            records.each do |record|
              (index[record.name.downcase] ||= []) << Mention.new(kind: kind, record: record)
            end
          end.sort_by { |key, _| -key.length }.to_h
        end

        def matched_names(text, keys)
          text.to_enum(:scan, SIGIL).filter_map { Regexp.last_match.end(0) }
              .filter_map { |offset| key_at(text, offset, keys) }
              .uniq
        end

        def key_at(text, offset, keys)
          remainder = text[offset..].to_s.downcase
          keys.find do |key|
            remainder.start_with?(key) && NAME_BOUNDARY.match?(remainder[key.length..].to_s)
          end
        end

        def label_for(record)
          return record.display_label if record.respond_to?(:display_label) && record.display_label.present?

          record.name
        end
      end
    end
  end
end
