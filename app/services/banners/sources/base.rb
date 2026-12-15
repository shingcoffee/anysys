# frozen_string_literal: true

module Banners
  module Sources
    # A source declares:
    # - `key`      — stable symbol; prefixes every message key it emits
    # - `position` — order among sources whose messages share a severity
    # - `messages(context)` — Array of Banners::Message, [] when it has nothing to say
    # and calls `register!` at the end of its class body.
    class Base
      class << self
        def key = raise(NotImplementedError)
        def position = raise(NotImplementedError)
        def messages(_context) = raise(NotImplementedError)

        def register!
          Sources.register(self)
        end

        private

        def routes = Rails.application.routes.url_helpers

        def message_key(suffix = nil) = [key, suffix].compact.join("-")

        def build_message(suffix = nil, **attributes)
          Message.new(key: message_key(suffix), source: key, **attributes)
        end

        # Suffixes of this source's dismissed keys, for sources that must filter
        # before their own query caps.
        def dismissed_suffixes(context)
          prefix = "#{key}-"
          context.dismissed_keys.filter_map { |stored| stored.delete_prefix(prefix) if stored.start_with?(prefix) }
        end
      end
    end
  end
end
