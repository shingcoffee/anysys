# frozen_string_literal: true

require "addressable/uri"

module Pages
  # Destinations an author-supplied page link may point at: http(s), mailto,
  # tel, and scheme-less relative paths, queries, and anchors.
  module LinkUrl
    SAFE_SCHEMES = %w[http https mailto tel].freeze
    FALLBACK = "#"
    # Browsers drop controls and treat backslashes as slashes while parsing, so
    # `java\tscript:` still runs as script. Reject them on the raw value.
    UNSAFE_CHARACTERS = /[\\\u0000-\u001f\u007f-\u009f]/

    module_function

    def safe?(value)
      raw = value.to_s
      return false if raw.match?(UNSAFE_CHARACTERS)

      url = raw.strip
      return false if url.empty?

      scheme = Addressable::URI.parse(url).scheme
      scheme.nil? || SAFE_SCHEMES.include?(scheme.downcase)
    rescue Addressable::URI::InvalidURIError
      false
    end

    def sanitize(value)
      safe?(value) ? value.to_s.strip : FALLBACK
    end
  end
end
