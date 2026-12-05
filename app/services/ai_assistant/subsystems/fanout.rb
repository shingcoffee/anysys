# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Runs a build's independent items a few at a time. Each thread runs inside
    # the Rails executor, so it checks out and returns its own database
    # connection, with the caller's Current attributes and locale. No item
    # starts once one returned false or raised; the first error is raised
    # again once every thread has finished.
    class Fanout
      def self.call(...) = new(...).call

      def initialize(items, threads:, &work)
        @items = items
        @threads = threads
        @work = work
        @halted = Concurrent::AtomicBoolean.new(false)
        @errors = Queue.new
      end

      # True when every item ran and none returned false.
      def call
        queue = Queue.new
        @items.each { |item| queue << item }
        queue.close
        context = [Current.attributes, I18n.locale]
        workers = Array.new([@threads, @items.size].min) { Thread.new { drain(queue, *context) } }
        ActiveSupport::Dependencies.interlock.permit_concurrent_loads { workers.each(&:join) }
        raise @errors.pop unless @errors.empty?

        @halted.false?
      end

      private

      def drain(queue, attributes, locale)
        Rails.application.executor.wrap do
          Current.set(attributes) do
            I18n.with_locale(locale) do
              while @halted.false? && (item = queue.pop)
                @halted.make_true unless @work.call(item)
              end
            end
          end
        rescue StandardError => e
          @halted.make_true
          @errors << e
        end
      end
    end
  end
end
