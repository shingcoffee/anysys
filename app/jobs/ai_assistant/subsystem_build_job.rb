# frozen_string_literal: true

module AiAssistant
  class SubsystemBuildJob < ApplicationJob
    queue_as :default
    self.enqueue_after_transaction_commit = true

    # A delayed provider retry can come due while a redelivered run of the same
    # build is still writing; nothing in the schema stops both from creating
    # the same entities, so one build runs one job at a time.
    limits_concurrency key: ->(build_id) { build_id }, duration: AiAssistant::SubsystemBuild::MAX_RUNNING_AGE

    # The build is started, and resumed, from inside an assistant turn. It
    # waits for that turn's reply so its own messages land after it.
    GENERATION_WAIT = 5.seconds

    def perform(build_id)
      build = AiAssistant::SubsystemBuild.unscoped.find_by(id: build_id)
      return if build.nil? || !build.running?
      return self.class.set(wait: GENERATION_WAIT).perform_later(build.id) if turn_in_progress?(build.conversation)

      Current.customer = build.customer
      locale = AiAssistant::Locale.for(user: build.user, customer: build.customer)
      I18n.with_locale(locale) { AiAssistant::Subsystems::Build.call(build: build) }
    ensure
      Current.reset
    end

    private

    def turn_in_progress?(conversation)
      generation = conversation.current_generation
      return false unless generation && AiAssistant::Generation::ACTIVE_STATUSES.include?(generation.status)

      !AiAssistant::Generation.stalled.exists?(generation.id)
    end
  end
end
