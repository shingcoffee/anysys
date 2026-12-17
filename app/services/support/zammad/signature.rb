# frozen_string_literal: true

require "openssl"

module Support
  module Zammad
    module Signature
      module_function

      # Zammad sends `X-Hub-Signature: sha1=<hex HMAC-SHA1(body, secret)>`.
      def valid?(raw_body:, header:, secret:)
        return false if secret.blank? || header.blank?

        expected = "sha1=#{OpenSSL::HMAC.hexdigest("SHA1", secret.to_s, raw_body.to_s)}"
        provided = header.to_s.strip
        ActiveSupport::SecurityUtils.secure_compare(expected, provided)
      end
    end
  end
end
