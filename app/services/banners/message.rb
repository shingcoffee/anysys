# frozen_string_literal: true

module Banners
  # One render-ready banner; every string is already translated. `key` must
  # stay the same for the same notice across requests.
  Message = Data.define(:key, :source, :severity, :title, :body, :actions, :dismissal) do
    def initialize(key:, source:, severity:, body:, title: nil, actions: [], dismissal: nil)
      key = key.to_s
      unless key.match?(KEY_FORMAT) && key.length <= KEY_MAX_LENGTH
        raise ArgumentError, "invalid banner key: #{key.inspect}"
      end
      severity = severity.to_sym
      raise ArgumentError, "unknown banner severity: #{severity.inspect}" unless SEVERITIES.include?(severity)

      super(key: key, source: source.to_sym, severity: severity, title: title, body: body,
            actions: actions.dup.freeze, dismissal: dismissal)
    end

    def dismissible? = !dismissal.nil?
  end
end
