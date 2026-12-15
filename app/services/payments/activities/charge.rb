# frozen_string_literal: true

module Payments
  module Activities
    # Starts (or resumes) a shopper's payment attempt for an order with one
    # provider and returns what the checkout page needs to render it.
    class Charge
      OPEN_STATUSES = %w[created pending].freeze

      def self.call(...) = new(...).call

      def initialize(customer:, order:, provider:, request:, openid: nil, save_card: false, user: nil, handoff_token: nil)
        @customer = customer
        @order = order
        @provider = provider
        @request = request
        @openid = openid
        @save_card = save_card
        @user = user
        @handoff_token = handoff_token
      end

      def call
        # Close siblings before the order lock so a Query that records a
        # capture is committed; raising OrderSettled inside with_lock would roll
        # that capture back and leave the order looking open.
        close_other_provider_attempts!
        # Serialized on the order so overlapping POSTs cannot each insert a
        # payment and call the PSP with two trade numbers.
        payment = order.with_lock do
          order.reload
          # Overlapping POSTs for two providers can both see "no siblings"
          # above; refuse if another attempt appeared before we insert.
          refuse_if_other_provider_inflight!
          prepare_attempt!
        end

        # The attempt and its idempotency key committed before any remote write.
        # Pending retries return the original payload without changing PSP
        # parameters to match a later request's browser or save-card choice.
        return response(payment) if AttemptSafety.reconcile_expired!(customer: customer, payment: payment)
        return response(payment) if payment.status == "pending"

        submit!(payment)
        response(payment)
      end

      private

      attr_reader :customer, :order, :provider, :request

      def prepare_attempt!
        raise Payments::Errors::OrderSettled, "order #{order.external_ref} is already #{order.status}" if order.status.in?(Payments::Order::SETTLED_STATUSES)
        if order.expires_at.present? && order.expires_at <= Time.current
          raise Payments::Errors::OrderExpired, "order #{order.external_ref} expired at #{order.expires_at}"
        end

        # handoff_token is set only on creation: a reused attempt keeps the token
        # of the session that first charged it, so a later shopper sharing the
        # order cannot re-stamp it to their own session.
        payment = open_attempts.where(provider: provider).first || begin
          Billing::Quota::Guard.check!(customer: customer, item_key: "payment", error: Payments::Errors::PlanLimitReached)
          Payments::Payment.create!(
            payment_order: order, provider: provider, flow: Payments::FlowSelector.call(request: request, provider: provider).to_s,
            out_trade_no: Payments::OutTradeNo.generate(prefix: "ch", customer_id: customer.id),
            amount: order.amount, user_id: @user&.id, handoff_token: @handoff_token
          )
        end
        PrepareAttempt.call(customer: customer, order: order, payment: payment, operation: "charge",
                            attributes: { openid: @openid, save_card: save_card?,
                                          client_ip: (request.remote_ip if request.respond_to?(:remote_ip)) })
        payment
      end

      # Card vaulting needs a signed-in user and a tokenizing gateway; it is
      # meaningless for QR/H5 flows.
      def save_card?
        @save_card && @user.present? && Payments::Gateways.for(provider).capabilities.include?(:tokenized_cards)
      end

      def submit!(payment)
        context = payment.attempt_context
        AttemptSafety.assert_write_binding!(customer: customer, payment: payment)
        begin
          result = Payments::Gateway.charge(customer: customer, order: order, payment: payment, flow: payment.flow.to_sym,
                                            openid: context["openid"], save_card: context["save_card"], user: payment.user)
        rescue Payments::Errors::ApiError => e
          payment.mark_failed!(reason: "#{e.class}: #{e.message}") if AttemptSafety.definitive_rejection?(e)
          raise
        end
        payment.mark_submitted!(result[:psp_transaction_id], result[:prepay_payload])
        record_save_card_placeholder!(payment.user, result) if context["save_card"]
      end

      def response(payment)
        payload = payment.prepay_payload.except(Payments::Payment::ATTEMPT_CONTEXT_KEY).with_indifferent_access
        { payment: payment, flow: payment.flow.to_sym, prepay_payload: payload }
      end

      # The card-setup webhook fills in the real card on this pending row.
      def record_save_card_placeholder!(user, result)
        intent_id = result[:psp_transaction_id].to_s.presence
        psp_customer_id = result[:psp_customer_id].to_s.presence
        return unless user && intent_id && psp_customer_id

        Payments::PaymentMethod.find_or_create_by!(
          customer_id: customer.id, provider: provider,
          psp_payment_method_id: "#{Payments::PaymentMethod::PENDING_TOKEN_PREFIX}#{intent_id}"
        ) do |payment_method|
          payment_method.user_id = user.id
          payment_method.psp_customer_id = psp_customer_id
          payment_method.status = "active"
        end
      end

      def open_attempts = Payments::Payment.where(payment_order_id: order.id, status: OPEN_STATUSES)

      def refuse_if_other_provider_inflight!
        return unless open_attempts.where.not(provider: provider).exists?

        raise Payments::Errors::OrderInFlight, "order #{order.external_ref} still has an open attempt with another provider"
      end

      def close_other_provider_attempts!
        open_attempts.where.not(provider: provider).find_each do |sibling|
          refuse_if_captured!(sibling)
          begin
            Payments::Gateway.close(customer: customer, payment: sibling)
          rescue Payments::Errors::Error => e
            Rails.logger.warn("[payments.charge] close sibling #{sibling.id}: #{e.class}: #{e.message}")
            refuse_if_captured!(sibling)
            raise Payments::Errors::OrderInFlight, "order #{order.external_ref} still has an open #{sibling.provider} attempt"
          end
          sibling.mark_closed!
        end
      end

      # A delayed webhook can leave a sibling "pending" after the PSP already
      # captured it. Closing it and charging another provider would collect
      # twice, so query first and stop if the order is already paid.
      def refuse_if_captured!(sibling)
        if sibling.status == "pending"
          Query.call(customer: customer, payment: sibling)
          sibling.reload
        end
        order.reload
        return unless sibling.status == "succeeded" || order.status.in?(Payments::Order::SETTLED_STATUSES)

        raise Payments::Errors::OrderSettled, "order #{order.external_ref} is already #{order.status.presence || sibling.status}"
      rescue Payments::Errors::ApiError
        nil
      end
    end
  end
end
