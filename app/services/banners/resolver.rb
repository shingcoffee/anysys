# frozen_string_literal: true

module Banners
  module Resolver
    MAX_VISIBLE = 3

    module_function

    def collect(context)
      return [] unless context.viewer?

      Sources.all.sort_by(&:position).flat_map do |source|
        source.messages(context)
      rescue StandardError => e
        # One broken source must not take down every admin page's chrome; raise
        # in test so the regression still fails loudly.
        raise if Rails.env.test?

        Rails.error.report(e, handled: true, context: { banner_source: source.key })
        []
      end.reject { |message| message.dismissible? && context.dismissed?(message.key) }
    end

    def call(context)
      ranked = collect(context).each_with_index.sort_by { |message, index|
        [ SEVERITIES.index(message.severity), index ]
      }.map(&:first)

      non_dismissible, dismissible = ranked.partition { |message| !message.dismissible? }
      remaining = [ MAX_VISIBLE - non_dismissible.size, 0 ].max
      allowed_keys = (non_dismissible + dismissible.first(remaining)).map(&:key).to_set
      ranked.select { |message| allowed_keys.include?(message.key) }
    end
  end
end
