# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Posts a build's assistant message and re-renders earlier ones so their
    # status and Cancel button match the row.
    module Messages
      def self.post(build, body, metadata = {})
        build.conversation.messages.create!(
          customer_id: build.customer_id, role: "assistant", status: "complete", body: body,
          metadata: metadata.merge("subsystem_build" => { "id" => build.id })
        )
      end

      def self.broadcast(build, message)
        AiAssistant::Stream.broadcast_message(message)
        build.conversation.messages.where.not(id: message.id)
             .where("json_extract(metadata, '$.subsystem_build.id') = ?", build.id)
             .find_each { |earlier| AiAssistant::Stream.broadcast_message_replace(earlier) }
      rescue StandardError => e
        Rails.logger.error("#{Build::LOG_TAG} broadcast failed build=#{build.id}: #{e.class}: #{e.message}")
      end
    end
  end
end
