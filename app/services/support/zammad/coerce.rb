# frozen_string_literal: true

module Support
  module Zammad
    module Coerce
      module_function

      def hash(source)
        (source.respond_to?(:attributes) ? source.attributes : source).to_h.deep_symbolize_keys
      end

      def time(value)
        return value if value.acts_like?(:time)

        Time.zone.parse(value.to_s) if value.present?
      rescue ArgumentError
        nil
      end

      def state_name(value)
        return value.to_s unless value.is_a?(Hash)

        value = value.with_indifferent_access
        (value[:name] || value[:state]).to_s
      end
    end
  end
end
