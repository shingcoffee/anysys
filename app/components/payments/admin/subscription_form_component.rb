# frozen_string_literal: true

module Payments
  module Admin
    # Two-step, server-rendered form for creating a member subscription.
    #
    # Step :choose (GET to +url+):
    #   Params: user_id, provider
    # Step :details (POST to +url+ via form_with scope: :subscription):
    #   Params: subscription[user_id], subscription[provider],
    #           subscription[plan_name], subscription[amount],
    #           subscription[currency], subscription[cycle],
    #           and subscription[payment_method_id] for token providers.
    #
    # +providers+ and +selected_provider+ are gateway classes
    # (.key / .display_name / .member_recurring_flow / .recurring_cycles /
    # .supported_currencies / .live_agreements_per_member).
    class SubscriptionFormComponent < ApplicationComponent
      include Payments::Labels

      def initialize(step:, url:, back_url:, members:, providers:,
                     selected_user: nil, selected_provider: nil, payment_methods: [],
                     values: {}, errors: nil)
        @step = step.to_sym
        @url = url
        @back_url = back_url
        @members = Array(members)
        @providers = Array(providers)
        @selected_user = selected_user
        @selected_provider = selected_provider
        @payment_methods = Array(payment_methods)
        @values = (values || {}).with_indifferent_access
        @errors = errors
      end

      attr_reader :step, :url, :back_url, :members, :providers,
                  :selected_user, :selected_provider, :payment_methods, :values, :errors

      def choose_step?
        step == :choose
      end

      def details_step?
        step == :details
      end

      def member_options
        members.map { |user| [label_for_member(user, blank: ""), member_id(user)] }
      end

      def provider_options
        providers.map { |gateway| [gateway.display_name, gateway.key.to_s] }
      end

      def selected_user_id
        values[:user_id].presence || member_id(selected_user)
      end

      def selected_provider_key
        selected_provider&.key&.to_s
      end

      def token_provider?
        Payments::Contracts::Subscription::TOKEN_FLOWS.include?(member_recurring_flow)
      end

      def agreement_provider?
        member_recurring_flow == :pay_and_sign
      end

      def missing_token_payment_methods?
        token_provider? && payment_methods.empty?
      end

      def agreement_info_message
        parts = [I18n.t("comp_payments.admin.subscriptions.form.agreement_note")]
        limit = selected_provider&.live_agreements_per_member
        if limit.present?
          parts << I18n.t("comp_payments.admin.subscriptions.form.agreement_limit", count: limit)
        end
        parts.join(" ")
      end

      def currency_options
        Array(selected_provider&.supported_currencies).map { |code| [code.to_s.upcase, code.to_s] }
      end

      def cycle_options
        Array(selected_provider&.recurring_cycles).map { |cycle| [label_for_cycle(cycle), cycle] }
      end

      def payment_method_options
        payment_methods.map { |pm| [pm.display_label, pm.id] }
      end

      def field_value(field)
        values[field]
      end

      def errors?
        errors.present? && error_messages.any?
      end

      def error_messages
        return [] if errors.blank?
        return Array(errors.full_messages) if errors.respond_to?(:full_messages)

        hash = errors.respond_to?(:to_hash) ? errors.to_hash : {}
        hash.flat_map { |_field, messages| Array(messages) }.map(&:to_s)
      end

      def field_errors(field)
        return [] if errors.blank?

        Array(errors[field]).map(&:to_s)
      end

      def field_invalid?(field)
        field_errors(field).any?
      end

      def field_error_id(field)
        "subscription_#{field}_error"
      end

      def field_aria(field)
        { invalid: field_invalid?(field), describedby: (field_error_id(field) if field_invalid?(field)) }
      end

      def field_error(field)
        return unless field_invalid?(field)

        tag.p(field_errors(field).join(I18n.t("comp_misc.toolbar.error_separator")), id: field_error_id(field), class: "mt-1 text-body-sm text-danger", role: "alert")
      end

      def default_currency
        field_value(:currency).presence || currency_options.first&.last
      end

      def default_cycle
        field_value(:cycle).presence || cycle_options.first&.last
      end

      private

      def member_recurring_flow
        selected_provider&.member_recurring_flow
      end

      def member_id(user)
        return if user.blank?

        user.respond_to?(:id) ? user.id : user
      end
    end
  end
end
