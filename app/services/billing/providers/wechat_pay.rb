# frozen_string_literal: true

module Billing
  module Providers
    class WechatPay < AgreementAdapter
      class << self
        def setup_kind = :pay_and_sign
        def not_found?(payload, _error = nil) = payload["err_code"] == "ORDERNOTEXIST"

        def correlate(account:, payload:)
          data = payload.deep_stringify_keys
          return unless %w[ADD DELETE].include?(data["change_type"].to_s)

          code = data["contract_code"].to_s
          return if code.blank?

          plan_id = account.credential(:papay_plan_id).to_s
          return if data["plan_id"].to_s != plan_id

          method = PaymentMethod.unscoped_by_tenant.find_by(
            merchant_account_id: account.id, provider: "wechat_pay", authorization_reference: code
          )
          return unless method

          [method, data]
        end
      end

      def setup(return_url:)
        raise ArgumentError, "WeChat Pay billing authorization signs during a payment"
      end

      def query
        Payments::Gateway.query_agreement(
          customer: Providers.platform, subscription: @method.payments_subscription,
          merchant_account: @method.merchant_account
        ).stringify_keys
      end

      def payload_from_verified_event(event)
        payload = event.payload
        return payload if %w[ADD DELETE].include?(payload["change_type"].to_s)

        query
      end

      def validate_identity!(payload)
        code = payload["contract_code"] || payload["authorization_reference"]
        unless code.to_s == @method.authorization_reference.to_s
          raise Payments::Errors::TenantMismatch, "different WeChat Pay agreement"
        end
        plan_id = payload["plan_id"]
        expected = @method.merchant_account.credential(:papay_plan_id).to_s
        if plan_id.present? && expected.present? && plan_id.to_s != expected
          raise Payments::Errors::TenantMismatch, "WeChat Pay plan_id does not match the merchant account"
        end
      end

      def assert_bound_authorization!(payload)
        validate_identity!(payload)
        id = payload["contract_id"] || payload["psp_agreement_id"]
        raise Payments::Errors::TenantMismatch, "WeChat Pay agreement is missing a contract_id" if approved?(payload) && id.blank?
      end

      def authorization_status(payload)
        return :revoked if payload["change_type"].to_s == "DELETE" || payload["state"].to_s == "terminated"
        return :approved if payload["change_type"].to_s == "ADD" || payload["state"].to_s == "signed"

        :pending
      end

      def agreement_attributes(payload)
        openid = payload["openid"]
        {
          psp_agreement_id: payload["contract_id"] || payload.fetch("psp_agreement_id"),
          ceiling: nil,
          label: nil,
          metadata: openid.present? ? { "openid" => openid } : nil
        }
      end

      private

      def approved?(payload) = authorization_status(payload) == :approved
    end
  end
end
