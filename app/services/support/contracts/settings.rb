# frozen_string_literal: true

require "reform/form"

module Support
  module Contracts
    class Settings < Reform::Form
      property :base_url
      property :callback_base_url
      property :group_name
      property :api_token, virtual: true

      validates :base_url, presence: true
      validates :group_name, presence: true
      validate :urls_are_http

      private

      def urls_are_http
        errors.add(:base_url, :invalid) if base_url.present? && !http_url?(base_url)
        errors.add(:callback_base_url, :invalid) if callback_base_url.present? && !http_url?(callback_base_url)
      end

      def http_url?(value)
        uri = URI.parse(value.to_s.strip)
        uri.is_a?(URI::HTTP) && uri.host.present?
      rescue URI::InvalidURIError
        false
      end
    end
  end
end
