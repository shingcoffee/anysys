# frozen_string_literal: true

module Customers
  # Read-only facts about one tenant for the platform owner's customer page:
  # who signed up, who administers it, how much it is used, and its billing.
  # Every query is pinned to the customer's id, so a trashed customer works too.
  class Overview
    ADMIN_ROLE_KEYS = %w[owner admin].freeze
    ADMINISTRATOR_LIMIT = 5

    Result = Data.define(:founder, :user_count, :role_counts, :last_sign_in_at,
                         :administrators, :administrator_count, :subscription,
                         :enabled_modules, :record_count) do
      def admin_count  = ADMIN_ROLE_KEYS.sum { |key| role_counts.fetch(key, 0) }
      def member_count = role_counts.fetch("member", 0)
      def more_administrators = [administrator_count - administrators.size, 0].max
    end

    def self.call(...) = new(...).call

    def initialize(customer:)
      @customer = customer
    end

    def call
      Result.new(
        founder: users.includes(:roles).order(:created_at, :id).first,
        user_count: users.count,
        role_counts: role_counts,
        last_sign_in_at: users.maximum(:last_sign_in_at),
        administrators: administrators.includes(:roles).order(:created_at, :id).limit(ADMINISTRATOR_LIMIT).to_a,
        administrator_count: administrators.count,
        subscription: subscription,
        enabled_modules: ::FeatureModules::Module.enabled_for_customer(@customer.id).order(:name).to_a,
        record_count: EntityEntry.where(customer_id: @customer.id).count
      )
    end

    private

    def users
      ::Authentication::User.where(customer_id: @customer.id)
    end

    def administrators
      users.where(id: users_with_roles(ADMIN_ROLE_KEYS).select(:id))
    end

    def users_with_roles(keys)
      users.joins(:roles).where(roles: { key: keys, system: true })
    end

    def role_counts
      users_with_roles(::Authentication::User::RESERVED_ROLE_KEYS).group("roles.key").distinct.count(:id)
    end

    # The live subscription when there is one, otherwise the latest ended one.
    def subscription
      scope = ::Billing::Subscription.where(customer_id: @customer.id).includes(:plan).order(created_at: :desc, id: :desc)
      scope.live.first || scope.first
    end
  end
end
