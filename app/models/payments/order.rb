# frozen_string_literal: true

module Payments
  class Order < ApplicationRecord
    self.table_name = "payment_orders"

    include TenantScoped
    include Payments::NormalizesAmount

    normalizes_payment_amount :amount, currency: :currency

    STATUSES = %w[pending paid partial_refund refunded closed failed].freeze

    # Once money has been captured (or partially/fully refunded) the order is in a
    # settled family that a later failed/closed attempt on the SAME order must not
    # overwrite — a second payment attempt failing cannot un-pay a paid order.
    SETTLED_STATUSES = %w[paid partial_refund refunded].freeze

    # Billing invoices ("billing-inv-<id>") and recurring periods
    # ("sub-<id>-<date>") are collected server-side. Their references are
    # predictable, so no shopper-facing surface may open them.
    BILLING_INVOICE_REF_PREFIX = "billing-inv-"
    SUBSCRIPTION_PERIOD_REF = /\Asub-(\d+)-\d{4}-\d{2}-\d{2}\z/

    def self.billing_invoice_ref(invoice_id) = "#{BILLING_INVOICE_REF_PREFIX}#{invoice_id}"
    def self.subscription_period_ref(subscription_id, date) = "sub-#{subscription_id}-#{date.to_date.iso8601}"

    has_many :payments, dependent: :destroy,
                        class_name: "Payments::Payment",
                        foreign_key: :payment_order_id

    validates :external_ref, presence: true, uniqueness: { scope: :customer_id }
    validates :amount,       presence: true, numericality: { greater_than: 0 }
    # Vendor-agnostic: a currency is valid if at least one registered gateway
    # supports it. CNY stays valid via Alipay/WeChat/Stripe; USD/EUR/etc become
    # valid via Stripe/PayPal. Orders store UPPERCASE; gateways declare lowercase.
    validates :currency, presence: true,
      inclusion: { in: ->(_) { Payments::Gateways.all.flat_map(&:supported_currencies).map(&:upcase).uniq } }
    validates :subject,      presence: true
    validates :status,       inclusion: { in: STATUSES }
    validates :customer_id,  presence: true

    def billing_invoice? = external_ref.to_s.start_with?(BILLING_INVOICE_REF_PREFIX)

    def billing_invoice_id = (external_ref.delete_prefix(BILLING_INVOICE_REF_PREFIX) if billing_invoice?)

    def subscription_id = external_ref.to_s[SUBSCRIPTION_PERIOD_REF, 1]&.to_i

    def internal_collection? = billing_invoice? || subscription_id.present?

    # A new shopper-initiated attempt may only start on an order that is
    # neither settled nor past its expiry.
    def assert_open_for_payment!
      raise Payments::Errors::OrderSettled, "order #{external_ref} is already #{status}" if status.in?(SETTLED_STATUSES)
      return unless expires_at.present? && expires_at <= Time.current

      raise Payments::Errors::OrderExpired, "order #{external_ref} expired at #{expires_at}"
    end

    # Idempotent + guarded transitions. A settled order (paid/…refund) is never
    # regressed by a later attempt: mark_paid! is a no-op once already settled,
    # and mark_failed! refuses to overwrite a settled order.
    # mark_paid! returns true only when this call settled the order.
    def mark_paid!(at)
      return false if status.in?(SETTLED_STATUSES)
      update!(status: "paid", paid_at: at)
    end

    def mark_failed!
      return if status.in?(SETTLED_STATUSES) || status == "failed"
      update!(status: "failed")
    end
  end
end
