# frozen_string_literal: true

module Support
  module Zammad
    # Payload for a public web article written by the acting customer user.
    module CustomerArticle
      module_function

      def build(body:, images:, **extra)
        {
          type: "web",
          sender: "Customer",
          internal: false,
          content_type: "text/plain",
          body: body.to_s.strip,
          attachments: Help::AttachmentRules.normalize(images).map { |file| encode(file) },
          **extra
        }
      end

      def encode(file)
        file.rewind
        {
          filename: file.original_filename,
          data: Base64.strict_encode64(file.read),
          "mime-type" => Help::AttachmentRules.content_type_for(file).presence || "application/octet-stream"
        }
      end
    end
  end
end
