# frozen_string_literal: true

module Billing
  class PaymentMethod < ApplicationRecord
    self.table_name = "billing_payment_methods"

    include TenantScoped

    STATUSES = %w[pending active failed removed].freeze
    REVOCATION_STATES = %w[none pending complete failed].freeze
    # Historical rows are intentionally left unbound by A's preflight/backfill.
    # They must remain removable; new authorizations always require an account.
    belongs_to :merchant_account, class_name: "Payments::MerchantAccount", optional: true
    belongs_to :authorized_by, class_name: "Authentication::User", optional: true

    belongs_to :payments_subscription,
               class_name: "Payments::Subscription",
               foreign_key: :payments_subscription_id,
               optional: true

    validates :customer_id, presence: true
    validates :provider,    presence: true
    validates :status,      inclusion: { in: STATUSES }
    validates :request_key, presence: true
    validates :revocation_state, inclusion: { in: REVOCATION_STATES }
    validates :merchant_account, presence: true, on: :create

    scope :active,         -> { where(status: "active") }
    scope :default_method, -> { active.where(is_default: true) }

    def active? = status == "active"
    def removed? = status == "removed"

    def authorization_expired?(at = Time.current) = authorization_expires_at.present? && authorization_expires_at <= at

    # Removed, or an unfinished authorization whose window has closed.
    def lapsed? = removed? || (authorization_expired? && !active?)

    # Billing vault tokens belong to the platform account, never to a user, and
    # stay bound to the tenant and administrator who authorized them.
    def owns_vault_token?(token, owner_id: Collector::PLATFORM_OWNER_CUSTOMER_ID)
      token.provider == provider && token.customer_id == owner_id && token.user_id.nil? &&
        token.billing_customer_id == customer_id && token.billing_authorized_by_id == authorized_by_id
    end
  end
end
