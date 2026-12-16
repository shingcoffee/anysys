# frozen_string_literal: true

module Payments
  # Shoppers returning from WeChat/Alipay do not have a user account, so the
  # payment result page is reachable without authentication (see
  # Payments::Storefront).
  class ResultsController < ApplicationController
    include Storefront

    # Terminal page for every checkout flow (QR poll, card widget, JSAPI, H5 all
    # land here once the payment resolves). When the shopper arrived through a
    # page → payment handoff and the payment succeeded, complete the invocation
    # and return them to the page author's configured exit_target. Otherwise
    # render the standalone result page.
    def show
      @payment = find_storefront_payment(params[:payment_id])
      raise ActiveRecord::RecordNotFound unless @payment

      refresh_pending_payment!

      completion = Payments::HandoffCompletion.call(
        session: session, customer: @customer, payment: @payment
      )
      if completion
        completion[:flash].each { |key, value| flash[key] = value }
        # A "url"-kind exit_target legitimately points at another host (e.g. a
        # vendor's own confirmation page). It is admin-configured and scheme-
        # restricted to http/https by ExitResolver,
        # so opt out of Rails' same-host redirect guard here.
        return redirect_to completion[:redirect_to], allow_other_host: true
      end

      render Payments::ResultComponent.new(payment: @payment, return_path: fallback_return_path)
    end

    private

    # Shoppers land here from JSAPI/H5/QR without a webhook having arrived
    # yet. Query the PSP so a completed capture is not shown as failure.
    def refresh_pending_payment!
      return unless @payment.status.in?(Payments::Payment::OPEN_STATUSES)

      Payments::Activities::Query.call(customer: @customer, payment: @payment)
      @payment.reload
    rescue Payments::Errors::Error
      # Leave the stored status; the result page still renders.
    end

    # Where the result page's "Return" CTA points when the handoff was not
    # auto-completed (direct payment, non-success, or already-cleared session).
    # Honors the page author's exit_target when the invocation is still present.
    def fallback_return_path
      invocation = current_invocation
      FeatureModules::ExitResolver.call(
        customer:            @customer,
        module_key:          "payment",
        session_exit_target: invocation&.dig(:exit_target),
        audience:            invocation&.dig(:audience)
      )
    rescue FeatureModules::CrossTenantViolation
      root_path
    end
  end
end
