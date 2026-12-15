# frozen_string_literal: true

module Admin
  module Modules
    module AiAssistant
      class MessagesController < ApplicationController
        include ::AiAssistant::MessageSending

        dashboard_menu_item :assistant

        # Feeds the composer's `@` menu with what this tenant owns.
        def mentions
          result = ::AiAssistant::Activities::ListMentions.call(customer: current_customer, viewer: current_user)
          return render_failure(result) unless result.success?

          render json: { mentions: result.mentions.map(&:as_json) }, status: :ok
        end

        def stop
          result = ::AiAssistant::Activities::CancelReply.call(**owner, conversation_id: message_params[:conversation_id])
          render json: {}, status: result.http_status
        end

        def regenerate
          result = ::AiAssistant::Activities::RegenerateLast.call(**owner, conversation_id: message_params[:conversation_id])
          return render_failure(result) unless result.success?

          render json: { message_id: result.message.id }, status: :accepted
        end

        # A Turbo form post from the reply's Undo button; the reply is redrawn
        # in place, carrying the refusal when the undo could not run.
        def undo
          result = ::AiAssistant::Activities::UndoWebsiteReply.call(**owner, message_id: params[:id])
          replace_reply(result, undo_errors: result.errors)
        end

        # Discard retires a parked proposal in place; no turn is spent.
        def discard_proposal
          replace_reply(::AiAssistant::Activities::DiscardProposal.call(**owner, message_id: params[:id]))
        end

        # Cancel stops the conversation's sub-system build; the reply is
        # redrawn with the build's new state.
        def cancel_build
          replace_reply(::AiAssistant::Activities::CancelSubsystemBuild.call(**owner, message_id: params[:id]))
        end

        private

        def owner = { customer: current_customer, user: current_user }

        def replace_reply(result, **options)
          return head(result.http_status) unless result.message

          component = ::AiAssistant::MessageComponent.new(message: result.message, **options)
          render turbo_stream: turbo_stream.replace(helpers.dom_id(result.message), component), status: result.http_status
        end
      end
    end
  end
end
