# frozen_string_literal: true

module Support
  # Public Zammad callback. No session/auth — trust is established by HMAC
  # signature verification inside HandleWebhook. ActionController::API skips
  # CSRF, TenantContext, RouteAuthorization, MFA, and paid-access gates
  # (same pattern as payments/email/sms webhooks).
  class ZammadWebhooksController < ActionController::API
    def create
      result = ::Support::Activities::HandleWebhook.call(
        raw_body: request.raw_post,
        signature: request.headers["X-Hub-Signature"]
      )
      head(result.success? ? :ok : :unauthorized)
    end
  end
end
