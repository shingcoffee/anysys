# frozen_string_literal: true

module Billing
  class CollectionAttempt < ApplicationRecord
    self.table_name = "billing_collection_attempts"
    include TenantScoped

    STATES = %w[prepared submitting pending requires_action succeeded failed unknown].freeze
    INFLIGHT_STATES = %w[prepared submitting pending requires_action unknown].freeze
    belongs_to :invoice, class_name: "Billing::Invoice", foreign_key: :billing_invoice_id
    belongs_to :payment, class_name: "Payments::Payment", optional: true
    belongs_to :payment_method, class_name: "Billing::PaymentMethod", foreign_key: :billing_payment_method_id, optional: true
    belongs_to :merchant_account, class_name: "Payments::MerchantAccount"

    def one_time? = billing_payment_method_id.nil?

    # A one-time payment is paid only through the checkout the provider returns
    # (client secret, PayPal order, QR code, redirect or JSAPI params). An
    # unknown attempt that never recorded one cannot have charged the buyer.
    def unissued_checkout?
      return false unless one_time? && state == "unknown" && payment && payment.psp_transaction_id.blank?

      payload = payment.prepay_payload.is_a?(Hash) ? payment.prepay_payload : {}
      payload.except(Payments::Payment::ATTEMPT_CONTEXT_KEY, "requires_action").compact_blank.empty?
    end
    validates :customer_id, :request_key, presence: true
    validates :ordinal, numericality: { only_integer: true, greater_than: 0 }
    validates :state, inclusion: { in: STATES }
    scope :inflight, -> { where(state: INFLIGHT_STATES) }
    scope :one_time, -> { where(billing_payment_method_id: nil) }
    scope :off_session, -> { where.not(billing_payment_method_id: nil) }
  end
end
