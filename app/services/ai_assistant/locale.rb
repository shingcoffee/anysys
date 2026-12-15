# frozen_string_literal: true

module AiAssistant
  # UI locale for a signed-in assistant turn (same chain as SetLocale for a
  # signed-in user). Not the module's `language` setting, which only steers
  # transcription.
  class Locale
    def self.for(user:, customer:)
      available = I18n.available_locales.index_by(&:to_s)
      [ user&.locale, customer&.locale ].filter_map { |value| available[value.to_s] }.first || I18n.default_locale
    end

    def self.with(user:, customer:, &)
      I18n.with_locale(self.for(user: user, customer: customer), &)
    end
  end
end
