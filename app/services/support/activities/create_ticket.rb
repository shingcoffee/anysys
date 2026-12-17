# frozen_string_literal: true

module Support
  module Activities
    class CreateTicket < Base
      Form = Struct.new(:subject, :body, :images, keyword_init: true)

      def initialize(customer:, user:, params:)
        @customer = customer
        @user = user
        @attributes = slice_params(params, :subject, :body, :images)
      end

      def call
        return failure(:owner_read_only) if @user.platform_owner?
        return failure(:not_configured) unless settings.configured?

        form = Form.new(@attributes)
        contract = Support::Contracts::Ticket.new(form)
        return contract_failure(contract) unless contract.validate(@attributes)

        with_zammad { persist!(form) }
      end

      private

      def persist!(form)
        subject = form.subject.to_s.strip
        zammad_user_id = Support::Zammad::Directory.user_id_for(@user)
        remote = Support::Zammad::Connection.open(on_behalf_of: zammad_user_id) do |client|
          client.ticket.create({
            title: subject,
            group: settings.group_name,
            customer_id: zammad_user_id,
            article: Support::Zammad::CustomerArticle.build(subject: subject, body: form.body, images: form.images)
          })
        end

        ticket = index!(remote, subject)
        Notifications::Stream.broadcast_help!(ticket: ticket)
        Result.ok(ticket)
      end

      # A webhook may index the ticket before the create response returns.
      def index!(remote, subject)
        updated_at = Support::Zammad::Coerce.time(remote.updated_at)
        SupportTicket.transaction do
          ticket = SupportTicket.unscoped_by_tenant.find_or_initialize_by(zammad_ticket_id: remote.id)
          if ticket.persisted? && ticket.customer_id != @customer.id
            raise Support::Zammad::Error, "ticket #{remote.id} is indexed for another customer"
          end

          ticket.update!(
            customer_id: @customer.id,
            user_id: ticket.user_id || @user.id,
            number: remote.number.to_s,
            title: remote.title.to_s.presence || subject,
            state: Support::Zammad::Coerce.state_name(remote.state).presence || "new",
            last_article_at: updated_at || Time.current,
            zammad_updated_at: updated_at
          )
          SupportTicketRead.record!(support_ticket: ticket, user_id: @user.id)
          ticket
        end
      end
    end
  end
end
