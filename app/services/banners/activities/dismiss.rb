# frozen_string_literal: true

module Banners
  module Activities
    class Dismiss
      Result = Data.define(:status, :message)

      def self.call(...) = new(...).call

      def initialize(context:, key:)
        @context = context
        @key = key.to_s
      end

      def call
        message = Resolver.collect(context).find { |row| row.key == key }
        return Result.new(status: :not_found, message: nil) unless message&.dismissible?

        ttl = message.dismissal.ttl
        BannerDismissal.record!(
          customer_id: context.customer.id,
          user_id: context.user.id,
          key: key,
          expires_at: ttl ? context.now + ttl : nil
        )
        Result.new(status: :dismissed, message: message)
      end

      private

      attr_reader :context, :key
    end
  end
end
