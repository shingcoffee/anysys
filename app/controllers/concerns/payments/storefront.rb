# frozen_string_literal: true

module Payments
  # Public-by-design shopper pages (checkout, status poll, result): shoppers
  # returning from a PSP have no session, so these render in a minimal
  # storefront layout without sign-in, with the tenant resolved from the URL.
  # Every record lookup is pinned to that tenant at the call site so a
  # reordered before_action cannot introduce a cross-tenant leak.
  module Storefront
    extend ActiveSupport::Concern

    included do
      # Reads the page → module handoff invocation from the session (tenant-checked).
      include FeatureModules::InvocationContext
      include ComponentPageRendering

      layout "payments_storefront"

      skip_before_action :authenticate_user!, raise: false

      before_action :set_customer
    end

    private

    def set_customer
      @customer = Customer.find(params[:customer_id])
      Current.customer = @customer
    end

    # Looked up by the high-entropy out_trade_no, not the sequential primary
    # key: an anonymous caller could otherwise enumerate ids to discover or
    # poll other payments in the tenant (and trigger billable PSP queries).
    # Returns nil unless the viewer may see the payment.
    def find_storefront_payment(lookup)
      lookup = lookup.to_s
      payment = Payments::Payment.find_by(customer_id: @customer.id, out_trade_no: lookup)
      payment ||= Payments::Payment.find_by(customer_id: @customer.id, id: lookup) if lookup.match?(/\A\d+\z/) && current_user&.platform_owner?
      payment if payment && Payments::ResultAccess.allowed?(payment: payment, user: current_user)
    end

    # Alipay and WeChat in-app browsers parse as Safari 16 / Chrome 69–105, which
    # ApplicationController's allow_browser :modern would 406. Same seam as
    # Oauth::BearerAuthenticatable — the anonymous lambda cannot be skipped.
    def allow_browser(versions:, block:)
    end
  end
end
