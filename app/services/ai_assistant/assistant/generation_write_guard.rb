# frozen_string_literal: true

module AiAssistant
  module Assistant
    # Serializes one assistant write against generation replacement. The
    # conversation row lock keeps start! from superseding the generation while
    # the guarded database mutation is in progress.
    #
    # The provider can think for minutes after ExecutionPolicy admitted the
    # turn, so every guarded write also re-reads the initiating user and the
    # module enablement: a revocation in the meantime rejects the write as
    # :unauthorized or :module_disabled.
    class GenerationWriteGuard
      class Rejected < StandardError
        attr_reader :state

        def initialize(state)
          @state = state
          super(state.to_s)
        end
      end

      # Runs a write under `guard` when the caller has one. The model's own turn
      # always passes a guard; a confirmation replay deliberately passes none,
      # because it already runs inside the conversation lock.
      def self.wrap(guard, &operation)
        return operation.call if guard.nil?

        guard.call(&operation)
      end

      def initialize(generation:)
        @generation = generation
      end

      # `authorize: false` is only for recording the turn's own reply, which
      # must still land (as a failure) after a revocation.
      def call(required_status: "running", authorize: true)
        conversation.with_lock do
          @generation.reload
          raise Rejected, rejection_state unless current_with_status?(required_status)

          authorize! if authorize
          yield
        end
      end

      def check!
        call { true }
      end

      private

      def conversation
        @conversation ||= @generation.conversation
      end

      def authorize!
        authorization = ExecutionPolicy.authorize_write(generation: @generation)
        raise Rejected, authorization.error_code unless authorization.allowed?
      end

      def current? = conversation.current_generation_id == @generation.id

      def current_with_status?(required_status)
        current? && @generation.status == required_status.to_s
      end

      # A cancelled turn the thread has since moved past is stale: the turn
      # that replaced it owns the thread now.
      def rejection_state
        case @generation.status
        when "cancelled" then current? ? :cancelled : :stale
        when "superseded" then :superseded
        else :stale
        end
      end
    end
  end
end
