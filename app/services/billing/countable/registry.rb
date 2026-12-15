# frozen_string_literal: true

module Billing
  module Countable
    module Registry
      module_function

      # Order is the initial catalog position, so new keys are appended.
      def all
        @all ||= [
          total("page", "content") { |customer| Page.for_customer(customer.id).count },
          total("entity", "content") { |customer| Entity.for_customer(customer.id).count },
          total("member", "platform") { |customer|
            live_users(customer).joins(:roles).where(roles: { customer_id: customer.id, key: "member" }).distinct.count
          },
          total("domain", "content") { |customer| EntityDomain.for_customer(customer.id).count },
          monthly("email", "communications") { |customer, month|
            Emails::Message.for_customer(customer.id).where(created_at: month).where.not(status: "suppressed").count
          },
          monthly("sms", "communications") { |customer, month|
            Sms::Message.for_customer(customer.id).where(created_at: month).where.not(status: "suppressed").count
          },
          monthly("payment", "commerce") { |customer, month|
            Payments::Payment.for_customer(customer.id).where(status: "succeeded", paid_at: month).count
          },
          total("user", "platform") { |customer| live_users(customer).count },
          monthly("ai_conversation", "platform") { |customer, month|
            AiAssistant::Conversation.for_customer(customer.id).where(created_at: month).count
          },
          total("website_page", "content") { |customer| WebsitePage.for_customer(customer.id).count }
        ].freeze
      end

      def keys = all.map(&:key)
      def find(key) = all.find { |definition| definition.key == key.to_s }
      def count_for(key, customer)
        definition = find(key)
        raise ArgumentError, "Unsupported billing counter" unless definition
        definition.count_for(customer)
      end

      def total(key, category, &counter) = ItemDefinition.new(key:, category:, period: "total", counter:)
      def monthly(key, category, &counter) = ItemDefinition.new(key:, category:, period: "monthly", counter:)
      def live_users(customer) = Authentication::User.unscoped.where(customer_id: customer.id).where.not(status: :trashed)
    end
  end
end
