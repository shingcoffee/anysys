# frozen_string_literal: true

module Billing
  module Admin
    # Collection recovery actions for an unpaid customer invoice. Status lives in
    # the invoice header; this row holds supporting copy and payment widgets.
    class PaymentCollectionBannerComponent < ApplicationComponent
      include Presentation

      attr_reader :invoice, :collection, :collection_state, :recovery_data

      def initialize(invoice:, collection:, collection_state:, stripe_recovery:, recovery_data:)
        @invoice = invoice
        @collection = collection
        @collection_state = collection_state
        @stripe_recovery = stripe_recovery
        @recovery_data = recovery_data
      end

      def render?
        supporting_copy? || stripe_recovery? || fact(invoice, :settlement_review_code).present?
      end

      def stripe_recovery? = @stripe_recovery

      def supporting_copy?
        fact(collection, :reason_key).present? || collection_state.to_s == "exhausted" || show_next_attempt?
      end

      def show_next_attempt?
        fact(collection, :next_attempt_at).present? && collection_state.to_s.in?(%w[ready retry_wait blocked])
      end
    end
  end
end
