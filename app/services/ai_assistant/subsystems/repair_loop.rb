# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Asks the model, checks the reply and sends its problems back until the
    # reply is usable or the attempts run out.
    class RepairLoop
      Outcome = Data.define(:value, :problems)
      NO_REPLY = "The model did not reply."
      NOT_JSON = "The reply is not one valid JSON object. Close every { and [ exactly once, " \
                 "and write nothing after the } that closes the object."

      def self.call(...) = new(...).call

      # +messages+: the opening messages. +reply+: what the fixed reply is, as
      # in "reply with <reply> only". The block gets each parsed reply (a Hash)
      # and returns its problems (an Array of strings), or the value to keep
      # when the reply is usable.
      def initialize(chat:, messages:, attempts:, reply: "the whole corrected JSON object", &check)
        @chat = chat
        @messages = messages
        @attempts = attempts
        @reply = reply
        @check = check
      end

      def call
        messages = @messages
        problems = []
        @attempts.times do
          text = AiAssistant::Providers.success_text(@chat.call(messages))
          return Outcome.new(nil, [NO_REPLY]) if text.nil?

          reply = AiAssistant::Assistant::JsonDocument.parse(text)
          verdict = reply.is_a?(Hash) ? @check.call(reply) : [NOT_JSON]
          return Outcome.new(verdict, []) unless verdict.is_a?(Array)

          problems = verdict
          messages += [{ role: "assistant", content: text }, { role: "user", content: repair(verdict) }]
        end
        Outcome.new(nil, problems)
      end

      private

      def repair(problems)
        "Fix these problems and reply with #{@reply} only:\n#{problems.map { |problem| "- #{problem}" }.join("\n")}"
      end
    end
  end
end
