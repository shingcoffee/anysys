# frozen_string_literal: true

require "ipaddr"
require "uri"

module Payments
  # A tenant notify_url_override becomes the PSP's settlement callback target,
  # so it must name a public HTTPS endpoint: no userinfo, no IP literal outside
  # public unicast space, and no single-label or local-only hostname.
  module NotifyUrl
    LOCAL_SUFFIXES = %w[localhost local localdomain internal home.arpa].freeze

    module_function

    def acceptable?(value)
      uri = URI.parse(value.to_s)
      uri.is_a?(URI::HTTPS) && uri.userinfo.nil? && public_host?(uri.hostname.to_s)
    rescue URI::InvalidURIError
      false
    end

    def public_host?(host)
      name = host.downcase.delete_suffix(".")
      address = ip_address(name)
      return OutboundHttp::PublicAddress.public?(name) if address

      labels = name.split(".")
      labels.size >= 2 && labels.last.match?(/\A[a-z]/) &&
        LOCAL_SUFFIXES.none? { |suffix| name == suffix || name.end_with?(".#{suffix}") }
    end
    private_class_method :public_host?

    def ip_address(name)
      IPAddr.new(name)
    rescue IPAddr::Error
      nil
    end
    private_class_method :ip_address
  end
end
