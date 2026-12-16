# frozen_string_literal: true

module Billing
  # Presents only the typed authorization action PaymentAuthorization returns
  # for a payment method; never a raw provider result or a browser-supplied
  # destination or field map.
  module AuthorizationActions
    private

    def controlled_action(action, payment_method)
      return unless action.is_a?(Hash)

      case action[:kind]&.to_sym
      when :stripe_setup
        return unless payment_method.provider == "stripe" && action[:publishable_key].present? && action[:client_secret].present?

        action.slice(:publishable_key, :client_secret).merge(kind: :stripe_setup)
      when :redirect
        { kind: :redirect, url: action[:url] } if redirect_destination?(action[:url], payment_method)
      when :provider_form
        return unless payment_method.provider == "alipay" && redirect_destination?(action[:action_url], payment_method) &&
                      action[:method].to_s.downcase == "post" && action[:fields].is_a?(Hash) &&
                      action[:fields].all? { |key, value| key.is_a?(String) && value.is_a?(String) }

        { kind: :provider_form, action_url: action[:action_url], method: "post", fields: action[:fields] }
      end
    end

    def redirect_destination?(value, payment_method)
      !!::Payments::Gateways.find(payment_method.provider)&.redirect_url_allowed?(value)
    end
  end
end
