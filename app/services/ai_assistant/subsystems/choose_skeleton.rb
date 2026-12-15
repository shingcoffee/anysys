# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # The page skeleton a build gives the domain it creates: one completion
    # picks the active skeleton that best fits the brief, the style the
    # domain's public and member pages render with. Nil when there is none to
    # pick from or the model never names a listed key; the domain then has no
    # skeleton and its pages keep their own theme.
    class ChooseSkeleton
      ATTEMPTS = 2
      BRIEF = %w[domain summary people scenarios].freeze
      ANSWER = "## Your reply\nChoose exactly one key from the Page skeletons list above, copied exactly as written, " \
               "and reply with this JSON object only: {\"page_skeleton\": \"<key>\"}"

      def self.call(...) = new(...).call

      def initialize(build:, chat:)
        @build = build
        @chat = chat
      end

      def call
        return if choices.empty?

        messages = [{ role: "system", content: AiAssistant::Assistant::Prompt::Document.read("subsystem_skeleton") },
                    { role: "user", content: instruction }]
        outcome = RepairLoop.call(chat: @chat, messages: messages, attempts: ATTEMPTS, reply: "the corrected JSON object") { |reply| review(reply) }
        outcome.value || unchosen(outcome.problems)
      end

      private

      def choices = @choices ||= PageSkeleton.active.to_a

      def review(reply)
        key = reply["page_skeleton"].to_s.strip
        return key if choices.any? { |row| row.key == key }

        ["#{key.presence || 'page_skeleton'} is not one of the listed keys. Choose one key from the Page skeletons list, copied exactly."]
      end

      def instruction
        [
          "## Brief\n```json\n#{JSON.pretty_generate(@build.brief.to_h.slice(*BRIEF))}\n```",
          "## Page skeletons (key | category | name: what it suits)\n#{choices.map { |row| line(row) }.join("\n")}",
          ANSWER
        ].join("\n\n")
      end

      def line(row) = "- #{row.key} | #{row.category} | #{row.name}: #{row.description.to_s.squish}"

      def unchosen(problems)
        Rails.logger.warn("#{Build::LOG_TAG} build=#{@build.id} page skeleton not chosen: #{problems.join(' | ')}")
        nil
      end
    end
  end
end
