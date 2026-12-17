# frozen_string_literal: true

module Support
  module Activities
    class FetchAttachment < Base
      def initialize(ticket:, viewer:, article_id:, attachment_id:)
        @ticket = ticket
        @viewer = viewer
        @article_id = article_id.to_i
        @attachment_id = attachment_id.to_i
      end

      def call
        with_zammad do
          payload = with_remote_ticket(@ticket, as: @viewer) { |zammad_ticket| download(zammad_ticket) }
          payload ? Result.ok(payload) : failure(:unavailable)
        end
      end

      private

      # Only attachments of public articles that really belong to this ticket.
      def download(zammad_ticket)
        remote = zammad_ticket.articles.find { |row| row.id.to_i == @article_id }
        article = remote && Support::Zammad::Article.from_api(remote)
        return unless article&.public? && article.ticket_id.to_i == @ticket.zammad_ticket_id

        attachment = article.attachments.find { |row| row.id.to_i == @attachment_id }
        return unless attachment

        file = remote.attachments.find { |row| row.id == attachment.id }
        { filename: attachment.filename, content_type: attachment.content_type, data: file.download }
      end
    end
  end
end
