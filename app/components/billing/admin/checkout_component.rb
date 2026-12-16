# frozen_string_literal: true

module Billing
  module Admin
    # The subscription checkout page: progress steps, the stage that needs the
    # admin now (choose a payment method, finish it at the provider, wait for
    # confirmation) beside the order summary, and the confirmation once paid.
    class CheckoutComponent < ApplicationComponent
      include Presentation

      STEPS = %i[review pay done].freeze
      STEP_BADGES = {
        complete: "bg-accent text-white",
        current: "bg-accent-subtle text-accent ring-1 ring-accent",
        upcoming: "bg-surface-active text-text-tertiary"
      }.freeze

      def initialize(customer_id:, quote:, plan: nil, invoice: nil, options: [], request_key: nil, coupon_code: nil,
                     coupon_errors: [], payment_error: nil, replaces_trial: false, payment_action: nil,
                     authorizing_method: nil, authorization_action: nil, saved_method_charging: false,
                     pending_provider: nil, deadline: nil, abandonable: false)
        @customer_id = customer_id
        @quote = quote
        @plan = plan
        @invoice = invoice
        @options = Array(options)
        @request_key = request_key
        @coupon_code = coupon_code
        @coupon_errors = coupon_errors
        @payment_error = payment_error
        @replaces_trial = replaces_trial
        @payment_action = payment_action
        @authorizing_method = authorizing_method
        @authorization_action = authorization_action
        @saved_method_charging = saved_method_charging
        @pending_provider = pending_provider
        @deadline = deadline
        @abandonable = abandonable
      end

      attr_reader :customer_id, :quote, :plan, :invoice, :options, :payment_action, :authorizing_method,
                  :authorization_action, :pending_provider, :deadline, :abandonable

      def stage
        return :done if invoice&.paid?
        return :authorize if authorizing_method && !authorizing_method.active?
        return :complete if payment_action
        return :processing if @saved_method_charging
        return :awaiting if pending_provider

        :choose
      end

      def step_state(step)
        current = STEPS.index(stage == :done ? :done : invoice ? :pay : :review)
        index = STEPS.index(step)
        index < current ? :complete : index == current ? :current : :upcoming
      end

      def total = billing_amount(quote.total_cents, quote.currency)

      def summary
        CheckoutSummaryComponent.new(quote: quote, customer_id: customer_id, plan_code: invoice ? nil : plan.code,
                                     coupon_code: @coupon_code, coupon_errors: @coupon_errors,
                                     replaces_trial: @replaces_trial)
      end

      def payment_options(legend: true)
        CheckoutPaymentOptionsComponent.new(
          options: options, currency: quote.currency, error: @payment_error, legend: legend,
          payment_required: quote.total_cents.positive?, submit_label: submit_label,
          url: invoice ? checkout_path : helpers.admin_settings_billing_checkouts_path(customer_id),
          method: invoice ? :patch : :post,
          hidden: invoice ? { request_key: @request_key } : { plan_code: plan.code, coupon_code: @coupon_code, request_key: @request_key }
        )
      end

      def submit_label
        return I18n.t("settings_billing.checkout.start_trial") if quote.trial?
        return I18n.t("settings_billing.checkout.subscribe") if quote.total_cents.zero?

        I18n.t("settings_billing.checkout.pay_amount", amount: total)
      end

      def payment_action_component
        PaymentActionComponent.new(
          action: payment_action, amount: total, currency: quote.currency, result_url: checkout_url,
          status_url: helpers.status_admin_settings_billing_checkout_path(customer_id, invoice, out_trade_no: fact(payment_action, :out_trade_no))
        )
      end

      def action_provider = provider_label(payment_action_component.provider_key)

      def authorizing_provider = provider_label(authorizing_method.provider)

      def authorization_action_component
        stripe = fact(authorization_action, :kind).to_s == "stripe_setup"
        AuthorizationActionComponent.new(
          action: authorization_action, provider: authorizing_method.provider,
          hint: I18n.t("settings_billing.checkout.authorize.#{stripe ? 'stripe_hint' : 'redirect_hint'}", provider: authorizing_provider, amount: total),
          submit_label: stripe ? submit_label : I18n.t("settings_billing.checkout.authorize.continue", provider: authorizing_provider),
          confirmation_url: authorization_path, result_url: checkout_url
        )
      end

      # Redirect and form authorizations come back here to be confirmed.
      def finish_authorization? = fact(authorization_action, :kind).to_s != "stripe_setup"

      def plan_name = quote.plan_name

      def paid_on = billing_date(invoice.paid_at)

      def checkout_path = helpers.admin_settings_billing_checkout_path(customer_id, invoice)
      def checkout_url = helpers.admin_settings_billing_checkout_url(customer_id, invoice)
      def confirm_path = helpers.confirm_admin_settings_billing_checkout_path(customer_id, invoice)
      def authorization_path = helpers.authorization_admin_settings_billing_checkout_path(customer_id, invoice)
      def invoice_path = helpers.admin_settings_billing_invoice_path(customer_id, invoice)
      def subscription_path = helpers.admin_settings_billing_subscription_path(customer_id)
    end
  end
end
