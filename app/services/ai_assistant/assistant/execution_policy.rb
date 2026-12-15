# frozen_string_literal: true

module AiAssistant
  module Assistant
    class ExecutionPolicy
      Result = Struct.new(:allowed, :error_code, keyword_init: true) do
        def allowed? = allowed
      end

      def self.call(...) = new(...).call

      # The part of the policy that can be revoked while the provider is
      # thinking, re-read from persisted state at each write boundary.
      def self.authorize_write(...) = new(...).authorize_write

      # An active admin of +customer_id+, or the platform owner.
      def self.authorized_user?(user, customer_id)
        return false unless user&.active?

        user.platform_owner? || (user.admin? && user.customer_id == customer_id)
      end

      def initialize(generation:)
        @generation = generation
      end

      def call
        return denied(:invalid_context) unless context_consistent?

        authorization = authorize_write
        return authorization unless authorization.allowed?
        return denied(:unconfigured) unless AiAssistant::ProviderSettings.active_for(:generation).present?

        allowed
      end

      def authorize_write
        return denied(:unauthorized) unless self.class.authorized_user?(current_user, @generation.customer_id)
        return denied(:module_disabled) unless FeatureModules::AiAssistant::Registration.enabled_for?(@generation.customer_id)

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

      # Read fresh at every write boundary, so a role change or deactivation
      # mid-turn takes effect at the next write.
      def current_user = Authentication::User.find_by(id: @generation.conversation.user_id)

      def allowed = Result.new(allowed: true)

      def denied(code) = Result.new(allowed: false, error_code: code)
    end
  end
end
