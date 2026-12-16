# frozen_string_literal: true

module Billing
  module Providers
    class Alipay < AgreementAdapter
      class << self
        def setup_kind = :redirect
        def default_charge_status = :succeeded
        def not_found?(payload, _error = nil) = payload["sub_code"] == "ACQ.TRADE_NOT_EXIST"

        def correlate(account:, payload:)
          data = payload.deep_stringify_keys
          return unless agreement_event?(data) && (data["external_agreement_no"].present? || data["agreement_no"].present?)

          if data["external_agreement_no"].present?
            return unless data["external_agreement_no"].start_with?("billing-pm-")

            method = PaymentMethod.unscoped_by_tenant.find_by(merchant_account_id: account.id, provider: "alipay",
              authorization_reference: data["external_agreement_no"])
            raise Payments::Errors::TenantMismatch, "billing agreement correlation unavailable" unless method

            [method, data]
          else
            mandate = Payments::Subscription.unscoped_by_tenant.find_by(customer_id: account.customer_id, provider: "alipay",
              psp_agreement_id: data["agreement_no"], managed_by: "billing")
            return unless mandate

            method = PaymentMethod.unscoped_by_tenant.find_by!(payments_subscription_id: mandate.id, merchant_account_id: account.id)
            [method, data.merge("external_agreement_no" => mandate.external_ref)]
          end
        end

        def agreement_event?(payload)
          %w[NORMAL STOP EXPIRED UNSIGN].include?(payload["status"] || payload["agreement_status"]) ||
            payload["notify_type"].to_s.include?("agreement")
        end
      end

      def setup(return_url:)
        result = Payments::Gateway.billing_agreement(customer: Providers.platform, subscription: @method.payments_subscription,
          merchant_account: @method.merchant_account, return_url: return_url)
        action = result.fetch(:action)
        result.merge(action: action.merge(fields: action.fetch(:fields).to_h.transform_keys(&:to_s).transform_values(&:to_s)))
      end

      # The page-sign form is signed locally for the same external agreement
      # number, so re-signing it performs no provider write.
      def pending_action(return_url:)
        unless @method.authorization_reference == @method.payments_subscription.external_ref
          raise Payments::Errors::TenantMismatch, "different Alipay agreement"
        end

        setup(return_url: return_url)[:action]
      end

      def query
        Payments::Gateway.billing_agreement(customer: Providers.platform, subscription: @method.payments_subscription,
          merchant_account: @method.merchant_account)
      end

      def payload_from_verified_event(event)
        payload = event.payload
        payload = query if (payload["status"] || payload["agreement_status"]).blank?
        payload
      end

      def assert_bound_authorization!(payload)
        mandate = @method.payments_subscription
        unless payload["external_agreement_no"] == mandate.external_ref && payload["agreement_no"].present?
          raise Payments::Errors::TenantMismatch, "different Alipay agreement"
        end
      end

      def authorization_status(payload)
        status = payload["status"] || payload["agreement_status"]
        return :revoked if %w[STOP EXPIRED UNSIGN].include?(status)
        return :approved if status == "NORMAL"

        :pending
      end

      def agreement_attributes(payload)
        {
          psp_agreement_id: payload.fetch("agreement_no"),
          ceiling: payload["single_quota"],
          label: payload["alipay_logon_id"].presence || payload["buyer_logon_id"].presence
        }
      end

      def readiness_reason(mandate:, invoice:, interval:)
        super || invoice_reason(mandate, invoice, interval)
      end

      private

      def invoice_reason(mandate, invoice, interval)
        return unless invoice
        return :reauthorization_required if interval != mandate.cycle || Payments::Money.new(mandate.amount, "CNY").smallest_unit < invoice.total_cents

        :reauthorization_required if collected_this_cycle?(mandate)
      end

      # CYCLE_PAY_AUTH authorizes a monthly frequency as well as a ceiling.
      # A proration/recovery must not silently collect twice in that cycle.
      def collected_this_cycle?(mandate)
        billing_timezone = Payments::Gateways::Alipay::TIMEZONE
        now = Time.current.in_time_zone(billing_timezone)
        day = mandate.created_at.in_time_zone(billing_timezone).day
        calendar_start = now.beginning_of_month.change(day: [day, now.end_of_month.day].min)
        if calendar_start > now
          previous = now.beginning_of_month - 1.month
          calendar_start = previous.change(day: [day, previous.end_of_month.day].min)
        end
        CollectionAttempt.unscoped_by_tenant.where(billing_payment_method_id: @method.id)
          .joins(:payment).where(payments: { status: "succeeded" }).where("payments.paid_at >= ?", calendar_start).exists?
      end
    end
  end
end
