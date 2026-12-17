# frozen_string_literal: true

module Support
  module Zammad
    # Fresh gem client per operation. on_behalf_of is mutable transport state
    # on the gem client, so the client is never shared across requests.
    class Connection
      def self.open(on_behalf_of: nil)
        settings = Support::ZammadSettings.instance
        raise NotConfigured unless settings.configured?

        client = ZammadAPI::Client.new(url: settings.base_url.chomp("/"), http_token: settings.api_token)
        client.on_behalf_of = on_behalf_of&.to_s
        yield client
      rescue ZammadAPI::Error, Faraday::Error => e
        raise Error, e.message
      end
    end
  end
end
