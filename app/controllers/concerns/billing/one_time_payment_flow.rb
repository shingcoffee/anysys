# frozen_string_literal: true

module Billing
  # Starts, polls and server-confirms a one-time invoice payment. Including
  # controllers set @invoice (tenant-scoped) and name their pages through
  # payment_page_path / paid_page_path and render_payment_failure.
  module OneTimePaymentFlow
    extend ActiveSupport::Concern

    # Defined on the controller itself: Rails hides a module's `status` from
    # action_methods because ActionController::Metal#status is internal.
    included do
      # GET JSON poll for QR / PayPal. Server-verified; browser hints unused.
      def status
        result = ::Billing::Activities::ConfirmOneTimePayment.call(invoice: @invoice, out_trade_no: params[:out_trade_no])
        return head :not_found if result.status == :invalid && result.reason == :payment_not_found

        @invoice.reload
        render json: { status: result.record&.payment&.status || (@invoice.paid? ? "succeeded" : "pending"),
                       invoice_status: @invoice.status }
      end

      # POST — server-verified confirmation. Browser payment hints are ignored.
      def confirm
        respond_with_payment(::Billing::Activities::ConfirmOneTimePayment.call(invoice: @invoice))
      end
    end

    private

    def start_one_time_payment(provider:, openid: nil, authorize_renewal: false)
      respond_with_payment(::Billing::Activities::StartOneTimePayment.call(
        invoice: @invoice, provider: provider, openid: openid, request: request,
        actor: current_user, authorize_renewal: authorize_renewal
      ))
    end

    def respond_with_payment(result)
      assign_billing_result(result)
      case result.status
      when :succeeded
        respond_with_redirect(paid_page_path, notice: t("admin_settings.flash.billing.collection.succeeded"),
                                              json: { status: "succeeded", invoice_url: absolute_url(paid_page_path) })
      when :action_required
        respond_with_redirect(payment_page_path, json: { status: "action_required", action: result.action,
                                                         checkout_url: absolute_url(payment_page_path) })
      when :pending
        respond_with_redirect(payment_page_path, notice: t("admin_settings.flash.billing.collection.pending"),
                                                 json: { status: "pending", checkout_url: absolute_url(payment_page_path) },
                                                 json_status: :accepted)
      else
        render_payment_failure(result)
      end
    end

    def absolute_url(path) = "#{request.base_url}#{path}"

    def respond_with_redirect(path, json:, notice: nil, json_status: :ok)
      respond_to do |format|
        format.html { redirect_to path, status: :see_other, notice: notice }
        format.json { render json: { invoice_id: @invoice.id, **json }, status: json_status }
      end
    end

    # An unpaid one-time attempt still awaiting provider confirmation that the
    # page cannot resume (e.g. the provider never returned a checkout).
    def pending_one_time_provider
      @invoice.collection_attempts.inflight.one_time.order(:ordinal).last&.payment&.provider
    end

    # Auto-collection may already be charging the saved method off-session.
    def saved_method_charging?
      @invoice.collection_attempts.inflight.off_session.exists?
    end
  end
end
