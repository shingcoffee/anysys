# frozen_string_literal: true

module Payments
  class WebhooksController < ActionController::API
    # PSP webhooks: no CSRF, no session/auth. ActionController::API skips all that.

    def create
      body = request.raw_post
      gateway_class = Payments::Gateways.for(params[:provider])
      Payments::WebhookDispatcher.call(provider: params[:provider],
                                       headers: request.headers.to_h,
                                       body: body)
      ack = gateway_class.notification_ack(body)
      ack ? render(body: ack[:body], content_type: ack[:content_type]) : head(:ok)
    rescue ArgumentError
      head :not_found
    rescue Payments::Errors::SignatureInvalid
      head :bad_request
    rescue Payments::Errors::TenantNotFound
      head :not_found
    rescue Payments::Errors::Error => e
      Rails.logger.error("[payments.webhook] #{e.class}: #{e.message}")
      head :internal_server_error
    end
  end
end
