# frozen_string_literal: true

module AiAssistant
  module Assistant
    # Untrusted model output for structured clarification. Drops anything it
    # cannot use; never fails a turn.
    class Questions
      MAX_QUESTIONS = 5
      MAX_OPTIONS = 8
      MAX_PROMPT_LENGTH = 300
      MAX_OPTION_LENGTH = 80
      MAX_TEXT_DEFAULT_LENGTH = 300
      MAX_ASSUMPTIONS = 5
      MAX_ASSUMPTION_LENGTH = 200
      TYPES = %w[single multiple text].freeze
      ELLIPSIS = "…"

      class << self
        def sanitize(raw)
          return [] unless raw.is_a?(Array)

          raw.filter_map { |item| sanitize_item(item) }
             .first(MAX_QUESTIONS)
             .map.with_index(1) { |item, index| { "id" => "q#{index}" }.merge(item) }
        rescue StandardError
          []
        end

        def sanitize_assumptions(raw)
          Array.wrap(raw).filter_map { |value| clip(value, MAX_ASSUMPTION_LENGTH).presence }
               .uniq(&:downcase).first(MAX_ASSUMPTIONS)
        rescue StandardError
          []
        end

        private

        def sanitize_item(item)
          return unless item.is_a?(Hash)

          item = item.stringify_keys
          prompt = clip(item["prompt"], MAX_PROMPT_LENGTH)
          return if prompt.blank?

          options = sanitize_options(item["options"])
          type = normalize_type(item["type"], options)
          default = item["default"]
          if %w[single multiple].include?(type) && options.size < 2
            type = "text"
            default = leftover_text_default(default, options)
          end

          {
            "prompt" => prompt,
            "type" => type,
            "options" => type == "text" ? [] : options,
            "default" => resolve_default(type, default, options)
          }
        end

        def sanitize_options(raw)
          return [] unless raw.is_a?(Array)

          raw.grep(String).map(&:squish).reject { |text| text.blank? || text.length > MAX_OPTION_LENGTH }
             .uniq(&:downcase).first(MAX_OPTIONS)
        end

        def normalize_type(type, options)
          return type if TYPES.include?(type)

          options.size >= 2 ? "single" : "text"
        end

        def leftover_text_default(default, options)
          usable_text_default?(default) ? default : options.first
        end

        def usable_text_default?(value)
          value.is_a?(String) && value.squish.present?
        end

        def resolve_default(type, default, options)
          case type
          when "single" then canonical_option(default, options)
          when "multiple" then multiple_default(default, options)
          else clip(default, MAX_TEXT_DEFAULT_LENGTH).presence
          end
        end

        def multiple_default(default, options)
          Array.wrap(default).filter_map { |value| canonical_option(value, options) }.uniq(&:downcase)
        end

        def canonical_option(value, options)
          return unless value.is_a?(String)

          needle = value.squish
          return if needle.blank?

          options.find { |option| option.casecmp?(needle) }
        end

        def clip(value, limit)
          return unless value.is_a?(String)

          value.squish.truncate(limit, omission: ELLIPSIS)
        end
      end
    end
  end
end
