# frozen_string_literal: true

module Payments
  # The payer's IP for PSP risk checks. Callers outside a web request (or
  # request doubles) may not expose one.
  module ClientIp
    def self.from(request) = (request.remote_ip if request.respond_to?(:remote_ip))
  end
end
