# frozen_string_literal: true

module Billing
  module Admin
    # Dedicated one-time invoice checkout: pay with the chargeable saved method,
    # or pick a provider and complete its payment step. While auto-collection
    # charges the saved method, it shows that progress instead.
    class OneTimePaymentComponent < ApplicationComponent
      include Presentation

      REMINDER_ICONS = { due: :alert, in_progress: :credit_card, awaiting_confirmation: :clock }.freeze
      REMINDER_SCOPE = "settings_billing.one_time_payment.reminder"

      def initialize(invoice:, customer_id:, providers:, post_url:, confirm_url:, result_url:, back_url:,
                     status_url: nil, payment_action: nil, saved_method: nil, saved_method_charging: false,
                     payable: false, deadline: nil, pending_provider: nil, error_message: nil, renewal_providers: [])
        @invoice = invoice
        @customer_id = customer_id.to_s
        @providers = Array(providers)
        @post_url, @confirm_url, @result_url, @back_url, @status_url = post_url, confirm_url, result_url, back_url, status_url
        @payment_action = payment_action
        @saved_method = saved_method
        @saved_method_charging = saved_method_charging
        @payable = payable
        @deadline = deadline
        @pending_provider = pending_provider
        @error_message = error_message
        @renewal_providers = Array(renewal_providers)
      end

      attr_reader :invoice, :customer_id, :providers, :payment_action, :saved_method, :saved_method_charging,
                  :payable, :deadline, :pending_provider, :post_url, :status_url, :confirm_url, :result_url,
                  :back_url, :error_message, :renewal_providers

      def reminder_state
        return unless payable
        return :in_progress if payment_action.present?

        pending_provider.present? ? :awaiting_confirmation : :due
      end

      def reminder_icon = REMINDER_ICONS.fetch(reminder_state)

      def reminder_title
        case reminder_state
        when :due then I18n.t("#{REMINDER_SCOPE}.due_titles.#{invoice.purpose}")
        when :in_progress then I18n.t("#{REMINDER_SCOPE}.in_progress_title", provider: action_provider_label)
        else I18n.t("#{REMINDER_SCOPE}.awaiting_title", provider: provider_label(pending_provider, providers))
        end
      end

      def reminder_body
        case reminder_state
        when :due then I18n.t("#{REMINDER_SCOPE}.due_body", amount: formatted_total)
        when :in_progress then I18n.t("#{REMINDER_SCOPE}.in_progress_body", provider: action_provider_label, amount: formatted_total)
        else I18n.t("#{REMINDER_SCOPE}.awaiting_body", provider: provider_label(pending_provider, providers), amount: formatted_total)
        end
      end

      def saved_method_payment_path = helpers.admin_settings_billing_invoice_payment_path(customer_id, invoice)

      def action_provider_label = provider_label(payment_action_component.provider_key, providers)

      def payment_action_component
        @payment_action_component ||= PaymentActionComponent.new(
          action: payment_action, amount: formatted_total, currency: invoice.currency,
          status_url: status_url, result_url: result_url
        )
      end

      def formatted_total = billing_amount(invoice.total_cents, invoice.currency)

      def status_variant = InvoiceDetailComponent::STATUS_BADGE_MAP.fetch(invoice.status.to_s, :default)

      def status_label
        key = invoice.status.to_s
        Billing::Invoice::STATUSES.include?(key) ? I18n.t("comp_billing.invoice_table.statuses.#{key}") : key
      end
    end
  end
end
