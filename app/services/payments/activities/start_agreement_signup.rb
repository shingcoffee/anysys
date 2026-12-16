# frozen_string_literal: true

module Payments
  module Activities
    # Starts WeChat Pay contractorder for a pending_sign payments-managed
    # subscription. The first period is this payment; HandleWebhook's ADD
    # notice activates with next_charge_at = signed_at + cycle so the
    # scheduler's first due period is the second cycle.
    #
    # Result status :started | :invalid. Ownership mismatches raise TenantMismatch.
    class StartAgreementSignup
      Result = Data.define(:status, :payment, :flow, :prepay_payload, :errors)
      OPENID_FORMAT = /\A[\w-]{1,128}\z/

      def self.call(...) = new(...).call

      def initialize(customer:, user:, subscription:, request:, openid: nil)
        @customer = customer
        @user = user
        @subscription = subscription
        @request = request
        @openid = openid.presence
      end

      def call
        guard_ownership!
        if (reason = signup_invalid_reason)
          return invalid(reason)
        end
        if (reason = openid_invalid_reason)
          return invalid(reason)
        end

        order = ensure_period_order
        payment = order.with_lock { prepare_attempt!(order) }

        return response(payment) if AttemptSafety.reconcile_expired!(customer: customer, payment: payment)
        if payment.status == "pending"
          store_payer_ref!
          return response(payment)
        end

        submit!(payment)
        store_payer_ref!
        response(payment)
      end

      private

      attr_reader :customer, :user, :subscription, :request, :openid

      def guard_ownership!
        unless subscription.customer_id == customer.id && subscription.user_id == user.id
          raise Payments::Errors::TenantMismatch, "subscription does not belong to the supplied member"
        end
      end

      def signup_invalid_reason
        return :provider_mismatch unless member_recurring_flow == :pay_and_sign
        return :not_payments_managed unless subscription.payments_managed?
        return :not_pending_sign unless subscription.status == "pending_sign"

        nil
      end

      def member_recurring_flow = Payments::Gateways.find(subscription.provider)&.member_recurring_flow

      def openid_invalid_reason
        return if openid.blank?
        return :openid_invalid unless openid.match?(OPENID_FORMAT)

        stored = subscription.metadata["payer_ref"]
        return :payer_ref_mismatch if stored.present? && stored != openid

        nil
      end

      def invalid(reason)
        Result.new(status: :invalid, payment: nil, flow: nil, prepay_payload: nil, errors: [reason])
      end

      def response(payment)
        Result.new(status: :started, payment: payment, flow: payment.flow.to_sym,
                   prepay_payload: payment.public_prepay_payload.with_indifferent_access, errors: [])
      end

      def ensure_period_order
        ref = Payments::Order.subscription_period_ref(subscription.id, subscription.created_at.to_date)
        Payments::Order.unscoped_by_tenant.find_or_create_by!(customer_id: customer.id, external_ref: ref) do |order|
          order.amount = subscription.amount
          order.currency = subscription.currency.to_s.upcase
          order.subject = subscription.plan_name
        end
      rescue ActiveRecord::RecordNotUnique
        Payments::Order.unscoped_by_tenant.find_by!(customer_id: customer.id, external_ref: ref)
      end

      def prepare_attempt!(order)
        order.assert_open_for_payment!

        payment = open_attempts(order).first ||
          CreateAttempt.call(customer: customer, prefix: "as", payment_order: order, provider: subscription.provider,
                             flow: selected_flow.to_s, amount: order.amount, user_id: user.id)
        PrepareAttempt.call(
          customer: customer, order: order, payment: payment, operation: "sign_with_payment",
          attributes: {
            subscription_id: subscription.id,
            agreement_code: subscription.agreement_code,
            openid: openid,
            client_ip: Payments::ClientIp.from(request),
            request_serial: (Time.current.to_i * 1000 + SecureRandom.random_number(1000))
          }
        )
        payment
      end

      def selected_flow
        flow = Payments::FlowSelector.call(request: request, provider: subscription.provider)
        flow == :jsapi && openid.blank? ? :qr : flow
      end

      def submit!(payment)
        AttemptSafety.assert_write_binding!(customer: customer, payment: payment)
        result = Payments::Gateway.sign_with_payment(
          customer: customer, order: payment.payment_order, payment: payment,
          subscription: subscription, flow: payment.flow.to_sym
        )
        payment.mark_submitted!(result[:psp_transaction_id], result[:prepay_payload])
      end

      def store_payer_ref!
        return if openid.blank? || subscription.metadata["payer_ref"].present?

        subscription.update!(metadata: subscription.metadata.merge("payer_ref" => openid))
      end

      def open_attempts(order)
        Payments::Payment.where(payment_order_id: order.id, provider: subscription.provider,
                                status: Payments::Payment::OPEN_STATUSES)
      end
    end
  end
end
