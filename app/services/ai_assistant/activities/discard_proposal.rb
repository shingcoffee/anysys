# frozen_string_literal: true

module AiAssistant
  module Activities
    # Discard on a pending proposal. The reply is reached only through a
    # conversation the caller owns, and the decline runs under the
    # conversation row lock, the same lock a generation holds while it
    # writes, so a discard never interleaves with consume. Spends no turn
    # and makes no vendor call.
    class DiscardProposal
      include AiAssistant::Activities::ConversationScoped

      class Result < Preflight::Result
        alias_method :message, :record
      end

      def self.call(...) = new(...).call

      def initialize(customer:, user:, message_id:)
        @customer = customer
        @user = user
        @message_id = message_id
      end

      def call
        failure = preflight_failure
        return failure if failure

        message = owned_reply(message_id)
        return not_found_failure unless message

        declined = message.conversation.with_lock do
          AiAssistant::Assistant::PendingConfirmation.decline!(message.reload, actor: user)
        end
        return fail_result(422, [ I18n.t("ai_assistant.assistant.proposal_not_pending") ], record: message) unless declined

        broadcast(message)
        success_result(message, http_status: 200)
      end

      private

      attr_reader :customer, :user, :message_id

      def broadcast(message)
        AiAssistant::Stream.broadcast_message_replace(message)
      rescue StandardError => e
        Rails.logger.error("[ai_assistant.discard_proposal] broadcast failed: #{e.class}: #{e.message}")
      end
    end
  end
end
