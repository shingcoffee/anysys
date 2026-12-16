# frozen_string_literal: true

module Billing
  module Admin
    # The provider step that authorizes a payment method for renewals: a
    # redirect to the provider, Alipay's signed form, or the Stripe card form
    # confirming a SetupIntent.
    class AuthorizationActionComponent < ApplicationComponent
      include Presentation

      def initialize(action:, provider:, confirmation_url:, result_url:, submit_label:, hint: nil,
                     setup_intent_url: nil, request_key: nil)
        @action = action
        @provider = provider
        @confirmation_url = confirmation_url
        @result_url = result_url
        @submit_label = submit_label
        @hint = hint
        @setup_intent_url = setup_intent_url
        @request_key = request_key
      end

      attr_reader :action, :provider, :hint, :submit_label

      def render? = kind.present?

      def kind
        value = fact(action, :kind).to_s
        return if value == "stripe_setup" && fact(action, :publishable_key).blank?

        value.presence_in(%w[redirect provider_form stripe_setup])
      end

      def stripe_data
        stripe_card_data(publishable_key: fact(action, :publishable_key), billing_setup: true,
                         setup_intent_url: @setup_intent_url, setup_client_secret: fact(action, :client_secret),
                         confirmation_url: @confirmation_url, request_key: @request_key, result_url: @result_url)
      end
    end
  end
end
