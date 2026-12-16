# frozen_string_literal: true

module Billing
  module Activities
    class SetUpPaymentMethod
      def self.call(...) = new(...).call

      def initialize(customer:, actor:, provider:, return_url:, request_key:)
        @customer = customer
        @actor = actor
        @provider = provider.to_s
        @return_url = return_url
        @request_key = request_key
      end

      def call
        raise ArgumentError, "setup must run after domain commit" if PaymentMethod.connection.transaction_open?
        return Billing::Result.invalid(:admin_required) unless PaymentAuthorization.authorizer?(actor, customer.id)

        @method = requests.first
        replayed = replay_result
        return replayed if replayed

        subscription = Entitlements.current_subscription(customer: customer)
        currency = subscription&.currency || CurrencyResolver.for_customer(customer)
        form = Contracts::PaymentMethod.new(@method || PaymentMethod.new)
        form.customer, form.currency = customer, currency
        unless form.validate(provider: provider, request_key: request_key)
          return Billing::Result.invalid(:provider_unavailable, payment_method: @method, form: form)
        end
        if Providers.adapter_class(provider).setup_kind == :pay_and_sign
          return Billing::Result.invalid(:pay_and_sign_required, payment_method: @method)
        end
        uri = URI.parse(return_url)
        return Billing::Result.invalid(:invalid_return_url) unless billing_settings_url?(uri)

        prepared = PrepareRenewalAuthorization.call(customer: customer, actor: actor, provider: provider, request_key: request_key,
          currency: currency, cycle: subscription&.interval || "monthly", subscription: subscription)
        return prepared if prepared.status == :invalid

        @method = prepared.payment_method
        uri.path = "/#{customer.id}/admin/settings/billing/payment_methods/#{@method.id}/authorization"
        adapter = Providers.for(@method)
        setup = adapter.setup(return_url: uri.to_s)
        record_setup!(adapter, setup)
        outcome(setup)
      rescue Payments::Errors::TransportError
        @method&.update!(failure_code: "authorization_unknown") unless @method&.removed? || @method&.active?
        Billing::Result.new(status: :pending, payment_method: @method, reason: :authorization_unknown)
      rescue Payments::Errors::CredentialsMissing
        Billing::Result.invalid(:provider_unavailable, payment_method: @method)
      rescue Payments::Errors::ApiError => error
        @method&.update!(status: "failed", failure_code: Providers.failure_code(error)) unless @method&.removed? || @method&.active?
        Billing::Result.invalid(:authorization_failed, payment_method: @method)
      rescue URI::InvalidURIError
        Billing::Result.invalid(:invalid_return_url)
      rescue ActiveRecord::RecordNotUnique
        method = requests.first!
        Billing::Result.new(status: method.active? ? :active : :pending, payment_method: method, reason: :concurrent_authorization)
      end

      private

      attr_reader :customer, :actor, :provider, :return_url, :request_key

      def requests = PaymentMethod.unscoped_by_tenant.where(customer_id: customer.id, request_key: request_key)

      # Resolves a repeated request key without starting another setup.
      def replay_result
        return unless @method
        return Billing::Result.invalid(:request_key_used, payment_method: @method) if @method.provider != provider || @method.removed?
        if @method.active?
          reason = Providers.readiness_reason(payment_method: @method)
          return Billing::Result.new(status: reason ? :invalid : :active, payment_method: @method, reason: reason)
        end
        Billing::Result.invalid(:authorization_expired, payment_method: @method) if @method.authorization_expired?
      end

      def billing_settings_url?(uri)
        %w[https http].include?(uri.scheme) && uri.host.present? && uri.userinfo.nil? &&
          uri.path.start_with?("/#{customer.id}/admin/settings/billing/")
      end

      def record_setup!(adapter, setup)
        Billing::Result.transaction(customer) do
          @method.reload
          bind_token_setup!(setup) if adapter.class.kind == :token
          adapter.remember_approval!(setup)
        end
      end

      def bind_token_setup!(setup)
        reference = setup.fetch(:reference)
        if @method.authorization_reference.present? && @method.authorization_reference != reference
          raise Payments::Errors::TenantMismatch, "setup intent correlation changed"
        end
        @method.update!(authorization_reference: reference)
        PaymentAuthorization.ensure_billing_token!(@method, setup.fetch(:psp_customer_id))
      end

      def outcome(setup)
        return Billing::Result.invalid(:method_removed, payment_method: @method) if @method.removed?
        return Billing::Result.new(status: :active, payment_method: @method) if @method.active?
        return PaymentAuthorization.confirm!(payment_method: @method) unless setup[:action]

        Billing::Result.new(status: :authorization_required, payment_method: @method, action: setup.fetch(:action))
      end
    end
  end
end
