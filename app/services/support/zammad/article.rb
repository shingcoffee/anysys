# frozen_string_literal: true

module Support
  module Zammad
    Article = Data.define(
      :id, :ticket_id, :sender, :from, :created_by_id, :body, :content_type,
      :internal, :created_at, :attachments
    ) do
      def agent? = sender.to_s == "Agent"

      def html? = content_type.to_s == "text/html"

      def public? = !internal

      def self.from_api(source)
        h = Coerce.hash(source)
        attachments = Array(h[:attachments]).map { |raw| Attachment.from_api(raw, article_id: h[:id]) }
        new(
          id: h[:id],
          ticket_id: h[:ticket_id],
          sender: h[:sender].to_s,
          from: h[:from].to_s,
          created_by_id: h[:created_by_id],
          body: h[:body].to_s,
          content_type: (h[:content_type].presence || "text/plain").to_s,
          internal: ActiveModel::Type::Boolean.new.cast(h[:internal]) != false,
          created_at: Coerce.time(h[:created_at]),
          attachments: attachments
        )
      end
    end
  end
end
