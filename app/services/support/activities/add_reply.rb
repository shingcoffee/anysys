# frozen_string_literal: true

module Support
  module Activities
    class AddReply < Base
      Form = Struct.new(:body, :images, keyword_init: true)

      def initialize(ticket:, user:, params:)
        @ticket = ticket
        @user = user
        @attributes = slice_params(params, :body, :images)
      end

      def call
        return failure(:owner_read_only) if @user.platform_owner?
        return failure(:ticket_closed) if @ticket.closed?
        return failure(:not_configured) unless settings.configured?

        form = Form.new(@attributes)
        contract = Support::Contracts::Reply.new(form)
        return contract_failure(contract) unless contract.validate(@attributes)

        with_zammad { persist!(form) }
      end

      private

      def persist!(form)
        remote = with_remote_ticket(@ticket, as: @user) do |zammad_ticket|
          zammad_ticket.article(Support::Zammad::CustomerArticle.build(body: form.body, images: form.images))
        end

        article = Support::Zammad::Article.from_api(remote)
        @ticket.update!(last_article_at: article.created_at || Time.current)
        SupportTicketRead.record!(support_ticket: @ticket, user_id: @user.id)
        Notifications::Stream.broadcast_help!(ticket: @ticket, article: article)
        Result.ok(article)
      end
    end
  end
end
