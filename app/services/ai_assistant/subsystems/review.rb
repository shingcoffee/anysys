# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # The platform owner's one review of a build's flows before anything is
    # built: a summary of the journeys and one question whose answer either
    # approves them or says what to change. Tenant admins' builds go ahead
    # without it.
    module Review
      LOCALES = %i[en zh-CN].freeze
      AUDIENCES = EntityAttributeAudience::AUDIENCES

      module_function

      def required?(build) = build.user&.platform_owner? == true

      def question
        { "prompt" => t("question"), "type" => "single", "options" => [t("approve"), t("change")] }
      end

      # The admin's answer approves outright when it picks Build (in any
      # locale) or skips the questions. Anything else they typed goes back to
      # the flows author, which tells an approval apart from a change.
      def approved?(body)
        answer = answer_of(body)
        approvals.any? { |text| text.casecmp?(answer) }
      end

      def feedback(body) = answer_of(body)

      def summary(flows, name:)
        lines = flows.journeys.map do |journey|
          steps = flows.steps(journey).each_with_index.map { |step, index| "#{index + 1}. #{step_line(step)}" }
          ["**#{journey['name']}** (#{t("audiences.#{flows.audience(journey)}")})", starts(flows, journey), *steps].compact.join("\n")
        end
        statuses = flows.objects.filter_map do |object|
          status = flows.status(object) or next
          "- #{t('status', record: object['name'], states: status['states'].join(t('separator')))}"
        end
        AiAssistant::Assistant::Markdown.paragraphs(
          t("intro", name: name), *lines, (statuses.any? ? [t("statuses"), *statuses].join("\n") : nil),
          (flows.not_covered.any? ? [t("not_covered"), *flows.not_covered.map { |item| "- #{item}" }].join("\n") : nil)
        )
      end

      def step_line(step)
        fields = Array(step["fields"])
        line =
          if fields.any?
            t("steps.#{step['kind']}", label: step["label"], record: step["object"], fields: fields.join(t("separator")))
          else
            t("steps_confirm", label: step["label"], record: step["object"])
          end
        move = status_move(step)
        move ? t("with_move", step: line, move: move) : line
      end

      def status_move(step)
        if step["paid_status"].present?
          t("moves.paid", state: step["paid_status"])
        elsif Array(step["status_choices"]).any?
          t("moves.picks", states: step["status_choices"].join(t("separator")))
        elsif step["status_to"].present?
          t("moves.to", state: step["status_to"])
        end
      end

      def starts(flows, journey)
        start = flows.start(journey) or return
        states = Array(start["status_in"])
        return t("starts_any", record: start["object"]) if states.empty?

        t("starts", record: start["object"], states: states.join(t("separator")))
      end

      # The question card sends "prompt\nanswer"; a typed reply is all answer.
      def answer_of(body)
        first, rest = body.to_s.strip.split("\n", 2)
        prompts = LOCALES.map { |locale| I18n.with_locale(locale) { t("question") } }
        (prompts.any? { |prompt| prompt.casecmp?(first.to_s.strip) } ? rest : body).to_s.strip
      end

      def approvals
        LOCALES.flat_map do |locale|
          I18n.with_locale(locale) do
            [t("approve"), I18n.t("ai_assistant.assistant.questions.skip_reply"), I18n.t("ai_assistant.assistant.questions.no_preference")]
          end
        end
      end

      def t(key, **) = I18n.t("ai_assistant.subsystems.review.#{key}", **)
    end
  end
end
