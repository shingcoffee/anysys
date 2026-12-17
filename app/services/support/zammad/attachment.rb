# frozen_string_literal: true

module Support
  module Zammad
    Attachment = Data.define(:id, :article_id, :filename, :size, :content_type) do
      def self.from_api(source, article_id: nil)
        h = Coerce.hash(source)
        prefs = h[:preferences].to_h.stringify_keys
        new(
          id: h[:id],
          article_id: h[:article_id] || article_id,
          filename: h[:filename].to_s,
          size: h[:size],
          content_type: (prefs["Mime-Type"].presence || prefs["Content-Type"].presence ||
                         h[:content_type].presence || "application/octet-stream").to_s
        )
      end
    end
  end
end
