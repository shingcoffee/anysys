# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Every model call a build makes. Before each call it records that the
    # build is alive and stops one that was cancelled; a reply the vendor could
    # not give raises, so the build retries later instead of failing.
    class ModelCall
      Stopped = Class.new(StandardError)
      Unavailable = Class.new(StandardError)
      Rejected = Class.new(StandardError)
      TRANSIENT = %i[unreachable empty].freeze

      def self.text(result)
        text = result.is_a?(Hash) ? result[:text].to_s.strip : ""
        text if result.is_a?(Hash) && result[:outcome] == :success && text.present?
      end

      # +chat+: callable(messages, **options) -> { outcome:, text: }.
      # +alive+: callable returning false once the build is no longer running.
      def initialize(chat:, alive: -> { true })
        @chat = chat
        @alive = alive
      end

      def call(messages, **options)
        raise Stopped unless @alive.call

        result = @chat.call(messages, **options)
        outcome = result.is_a?(Hash) ? result[:outcome] : nil
        raise Rejected, outcome.to_s if outcome == :configuration_error
        raise Unavailable, outcome.to_s if TRANSIENT.include?(outcome) || (outcome == :success && self.class.text(result).nil?)

        result
      end
    end
  end
end
