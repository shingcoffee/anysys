# frozen_string_literal: true

module Support
  module Activities
    class FetchThread < Base
      def initialize(ticket:, viewer:)
        @ticket = ticket
        @viewer = viewer
      end

      def call
        with_zammad do
          remotes = with_remote_ticket(@ticket, as: @viewer, &:articles)
          articles = remotes.map { |row| Support::Zammad::Article.from_api(row) }.select(&:public?)
          Result.ok(articles.sort_by { |article| [ article.created_at || Time.at(0), article.id.to_i ] })
        end
      end
    end
  end
end
