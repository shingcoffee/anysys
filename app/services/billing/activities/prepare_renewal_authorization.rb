# frozen_string_literal: true

module Billing
  module Activities
    class PrepareRenewalAuthorization
      def self.call(...) = new(...).call

      def initialize(customer:, actor:, provider:, request_key:, currency:, cycle:, subscription:)
        @customer = customer
        @actor = actor
        @provider = provider.to_s
        @request_key = request_key
        @currency = currency
        @cycle = cycle
        @subscription = subscription
        @adapter = Providers.adapter_class(@provider)
      end

      def call
        scope = PaymentMethod.unscoped_by_tenant.where(customer_id: customer.id, request_key: request_key)
        Billing::Result.transaction(customer) do
          method = scope.first
          if method && (method.provider != provider || method.removed?)
            next Billing::Result.invalid(:request_key_used, payment_method: method)
          end
          method ||= create_method(scope)
          Billing::Result.new(status: :pending, payment_method: method)
        end
      end

      private

      attr_reader :customer, :actor, :provider, :request_key, :currency, :cycle, :subscription

      def create_method(scope)
        account = Payments::CredentialResolver.call(customer: Providers.platform, provider: provider)
        method = scope.create!(provider: provider, status: "pending", merchant_account_id: account.id, authorized_by_id: actor.id,
          requested_default: true, is_default: false, authorization_expires_at: 24.hours.from_now, revocation_state: "none")
        agreement_code = Payments::Subscription.generate_agreement_code if pay_and_sign?
        mandate = Payments::Subscription.create!(customer_id: Collector::PLATFORM_OWNER_CUSTOMER_ID,
          provider: provider, currency: currency.downcase, cycle: cycle, amount: BigDecimal(authorization_ceiling.to_s) / 100,
          plan_name: I18n.t("settings_billing.payment_methods.mandate_name"),
          external_ref: "billing-pm-#{customer.id}-#{provider}-#{method.id}", status: "pending_sign",
          agreement_code: agreement_code,
          managed_by: "billing", metadata: { "billing_owned" => true, "billing_payment_method_id" => method.id, "billing_customer_id" => customer.id,
            "billing_authorization_context" => { "merchant_account_id" => account.id, "provider" => account.provider,
              "merchant_id" => account.merchant_id, "mode" => account.mode } }, next_charge_at: nil)
        method.update!(payments_subscription: mandate, authorization_reference: authorization_reference(mandate, agreement_code))
        method
      end

      def pay_and_sign? = @adapter&.setup_kind == :pay_and_sign

      # Token providers record their reference when the setup returns one.
      def authorization_reference(mandate, agreement_code)
        if pay_and_sign?
          agreement_code
        elsif @adapter&.kind == :agreement
          mandate.external_ref
        end
      end

      # Compare only prices in the actual authorization currency/cadence.
      def authorization_ceiling
        catalog = Billing::Plan.active.where(interval: cycle).map { |plan| plan.price_cents_for(currency) }.max.to_i
        base = [catalog, subscription&.amount_cents.to_i, 1].max
        issued = if subscription
          subscription.invoices.where(currency: currency, status: %w[open uncollectible])
            .select { |invoice| invoice.terms_snapshot["interval"] == cycle }.map(&:total_cents).max.to_i
        else
          0
        end
        [base + base * Billing::Settings.current.tax_rate_bps / 10_000, issued, 1].max
      end
    end
  end
end
