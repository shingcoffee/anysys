# frozen_string_literal: true

module Support
  module Activities
    class HandleWebhook < Base
      def initialize(raw_body:, signature:)
        @raw_body = raw_body.to_s
        @signature = signature
      end

      def call
        unless Support::Zammad::Signature.valid?(raw_body: @raw_body, header: @signature, secret: settings.webhook_secret)
          return Result.failure([], errors: { base: [ :unauthorized ] })
        end

        data = payload["ticket"]
        return Result.ok unless data.is_a?(Hash)

        row = SupportTicket.unscoped_by_tenant.find_by(zammad_ticket_id: data["id"]) || backfill_candidate(data)
        return Result.ok unless row

        article = Support::Zammad::Article.from_api(payload["article"]) if payload["article"].is_a?(Hash)
        apply!(row, data, article)
        Result.ok(row)
      end

      private

      def payload
        @payload ||= begin
          parsed = JSON.parse(@raw_body)
          parsed.is_a?(Hash) ? parsed : {}
        rescue JSON::ParserError
          {}
        end
      end

      # A ticket opened in Zammad by one of our mapped users, not yet indexed.
      def backfill_candidate(data)
        org = Support::ZammadOrganization.unscoped_by_tenant.find_by(zammad_organization_id: data["organization_id"])
        return unless org

        mapping = Support::ZammadUser.unscoped_by_tenant.find_by(customer_id: org.customer_id, zammad_user_id: data["customer_id"])
        return unless mapping

        SupportTicket.unscoped_by_tenant.new(
          zammad_ticket_id: data["id"], customer_id: mapping.customer_id, user_id: mapping.user_id
        )
      end

      def apply!(row, data, article)
        updated_at = Support::Zammad::Coerce.time(data["updated_at"])
        stamp = article&.created_at || updated_at || Time.current
        attrs = { last_article_at: [ row.last_article_at, stamp ].compact.max }
        attrs.merge!(ticket_attributes(row, data, updated_at)) if fresh?(row, updated_at)

        new_agent_reply = article&.agent? && article.public? &&
                          (row.last_agent_article_at.blank? || stamp > row.last_agent_article_at)
        attrs[:last_agent_article_at] = stamp if new_agent_reply

        row.update!(attrs)
        Notifications::Stream.broadcast_help!(ticket: row, article: article) if new_agent_reply
      end

      def ticket_attributes(row, data, updated_at)
        {
          number: data["number"].to_s.presence || row.number,
          title: data["title"].to_s.presence || row.title,
          state: Support::Zammad::Coerce.state_name(data["state"]).presence || row.state,
          zammad_updated_at: updated_at || row.zammad_updated_at
        }
      end

      # Deliveries can arrive out of order; never let an older snapshot win.
      def fresh?(row, updated_at)
        return true if row.zammad_updated_at.blank?
        return false if updated_at.blank?

        updated_at >= row.zammad_updated_at
      end
    end
  end
end
