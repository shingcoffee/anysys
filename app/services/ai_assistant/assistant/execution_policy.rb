# frozen_string_literal: true

module AiAssistant
  module Assistant
    class ExecutionPolicy
      Result = Struct.new(:allowed, :error_code, keyword_init: true) do
        def allowed? = allowed
      end

      def self.call(generation:)
        new(generation: generation).call
      end

      # The part of the policy that can be revoked while the provider is
      # thinking, re-read from persisted state at each write boundary.
      def self.authorize_write(generation:)
        new(generation: generation).authorize_write
      end

      def initialize(generation:)
        @generation = generation
      end

      def call
        return denied(:invalid_context) unless context_consistent?

        authorization = authorize_write
        return authorization unless authorization.allowed?
        return denied(:unconfigured) unless provider_configured?

        allowed
      end

      def authorize_write
        return denied(:unauthorized) unless authorized_user?
        return denied(:module_disabled) unless module_enabled?

        allowed
      end

      private

      def context_consistent?
        conversation = @generation.conversation
        message = @generation.user_message
        @generation.customer_id == conversation.customer_id &&
          message.customer_id == conversation.customer_id &&
          message.conversation_id == conversation.id &&
          message.user?
      end

      def authorized_user?
        user = Authentication::User.find_by(id: @generation.conversation.user_id)
        return false unless user&.active?
        return true if user.platform_owner?

        user.admin? && user.customer_id == @generation.customer_id
      end

      def module_enabled?
        FeatureModules::Module.enabled?(
          key: AiAssistant::Activities::Preflight::MODULE_KEY,
          customer_id: @generation.customer_id
        )
      end

      def provider_configured?
        AiAssistant::ProviderSettings.active_for(:generation).present?
      end

      def allowed
        Result.new(allowed: true)
      end

      def denied(code)
        Result.new(allowed: false, error_code: code)
      end
    end
  end
end
