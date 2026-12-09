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

      # +messages+: the opening messages. +repair+: callable(problems) -> the user
      # message asking for a fix. The block gets each parsed reply (a Hash) and
      # returns its problems (an Array of strings), or the value to keep when the
      # reply is usable.
      def initialize(chat:, messages:, attempts:, repair:, &check)
        @chat = chat
        @messages = messages
        @attempts = attempts
        @repair = repair
        @check = check
      end

      def call
        messages = @messages
        problems = []
        @attempts.times do
          text = ModelCall.text(@chat.call(messages))
          return Outcome.new(nil, [NO_REPLY]) if text.nil?

          reply = AiAssistant::Assistant::JsonDocument.parse(text)
          verdict = reply.is_a?(Hash) ? @check.call(reply) : [NOT_JSON]
          return Outcome.new(verdict, []) unless verdict.is_a?(Array)

          problems = verdict
          messages += [{ role: "assistant", content: text }, { role: "user", content: @repair.call(verdict) }]
        end
        Outcome.new(nil, problems)
      end
    end
  end
end
