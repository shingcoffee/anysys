# frozen_string_literal: true

module Support
  module Activities
    class CloseTicket < Base
      def initialize(ticket:, user:)
        @ticket = ticket
        @user = user
      end

      def call
        return failure(:owner_read_only) if @user.platform_owner?
        return failure(:ticket_closed) if @ticket.closed?
        return failure(:not_configured) unless settings.configured?

        with_zammad { persist! }
      end

      private

      def persist!
        with_remote_ticket(@ticket, as: @user) do |zammad_ticket|
          zammad_ticket.state = "closed"
          zammad_ticket.save
        end

        @ticket.update!(state: "closed")
        Notifications::Stream.broadcast_help!(ticket: @ticket)
        Result.ok(@ticket)
      end
    end
  end
end
