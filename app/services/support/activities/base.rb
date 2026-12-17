# frozen_string_literal: true

module Support
  module Activities
    class Base
      def self.call(...) = new(...).call

      private

      def settings
        @settings ||= Support::ZammadSettings.instance
      end

      def failure(key)
        Result.failure(I18n.t("support.errors.#{key}"))
      end

      def contract_failure(contract, model: nil)
        Result.failure(contract.errors.full_messages, errors: contract.errors.messages.to_h, model: model)
      end

      def slice_params(params, *keys)
        params.to_h.symbolize_keys.slice(*keys)
      end

      # `detailed` surfaces Zammad's own message, for platform-owner diagnostics.
      def with_zammad(detailed: false)
        yield
      rescue Support::Zammad::NotConfigured
        failure(:not_configured)
      rescue Support::Zammad::IdentityConflict
        failure(:identity_conflict)
      rescue Support::Zammad::Error => e
        detailed ? Result.failure(e.message) : failure(:unavailable)
      end

      # Yields the remote ticket. The platform owner reads with the agent
      # token; everyone else acts as their own Zammad customer user.
      def with_remote_ticket(ticket, as:)
        on_behalf_of = Support::Zammad::Directory.user_id_for(as) unless as.platform_owner?
        Support::Zammad::Connection.open(on_behalf_of: on_behalf_of) do |client|
          yield client.ticket.find(ticket.zammad_ticket_id)
        end
      end
    end
  end
end
