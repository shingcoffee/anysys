# frozen_string_literal: true

require "base64"

module Payments
  module Gateways
    # PayPal Standard Checkout — Orders v2 API + Smart Payment Buttons.
    # Flow: server creates an Order (CAPTURE intent), browser approves via
    # Smart Buttons, server captures once the button callback fires (or the
    # status-poll/reconcile cron picks up APPROVED orders).
    #
    # Implements the Payments::Gateways::Base API surface via REST calls through
    # OutboundHttp (the app's Faraday wrapper) — Basic-auth OAuth2 token + Bearer
    # JSON. Deliberately NOT on a PayPal SDK (evaluated 2026-07-15): the legacy
    # Ruby SDKs are deprecated, and the official paypal-server-sdk 2.3.0 covers
    # orders/payments/vault/transaction_search/subscriptions/oauth but NOT
    # notifications/verify-webhook-signature — the one security-sensitive call —
    # so adopting it would split this gateway across two HTTP transports for
    # byte-identical behavior. Revisit when the SDK gains a notifications API.
    #
    # Credential fields (stored in encrypted credentials blob on MerchantAccount):
    #   - client_id      (string, not encrypted — sent to the browser for Smart Buttons)
    #   - client_secret  (password, encrypted)
    #   - webhook_id     (string, not encrypted — referenced during signature verification)
    #
    # Flow: :card only (Smart Payment Buttons handle card + PayPal wallet in one widget).
    #
    # Named `Paypal` (not `PayPal`) to satisfy Zeitwerk's file-to-constant mapping
    # (`paypal.rb` → `Paypal`).
    class Paypal < Base
      include Base::TokenRecurring

      NONEXECUTION_ISSUES = %w[INSTRUMENT_DECLINED INVALID_PARAMETER_VALUE MISSING_REQUIRED_PARAMETER CURRENCY_NOT_SUPPORTED].freeze
      APPROVE_URL_HOSTS = %w[paypal.com www.paypal.com sandbox.paypal.com www.sandbox.paypal.com].freeze
      APPROVE_URL_PATH = "/agreements/approve"
      REFUND_STATUSES = { "COMPLETED" => :succeeded, "CANCELLED" => :failed, "FAILED" => :failed }.freeze
      # An order is COMPLETED once capture was attempted; only the capture's own
      # status says whether funds moved.
      # https://developer.paypal.com/docs/api/orders/v2/#orders_capture
      CAPTURE_STATUSES = { "COMPLETED" => :succeeded, "DECLINED" => :failed, "FAILED" => :failed }.freeze
      DISPUTE_EVENTS = %w[CUSTOMER.DISPUTE.CREATED CUSTOMER.DISPUTE.UPDATED CUSTOMER.DISPUTE.RESOLVED].freeze
      APPROVED_SETUP_STATUSES = %w[APPROVED VAULTED TOKENIZED].freeze
      PENDING_SETUP_STATUSES  = %w[CREATED PAYER_ACTION_REQUIRED].freeze

      class << self
        def key          = "paypal"
        def display_name = "PayPal"

        def supported_flows = %i[card]

        def capabilities
          %i[one_time recurring tokenized_cards refunds webhooks]
        end

        def refund_replay_window = 44.days
        def member_recurring_flow = :wallet

        def redirect_url_allowed?(url) = https_destination?(url, hosts: APPROVE_URL_HOSTS, path: APPROVE_URL_PATH)

        def supported_currencies
          %w[usd eur gbp cad aud jpy chf hkd sgd nzd sek dkk nok pln]
        end

        def credential_fields
          [
            { name: :client_id,     label: "Client ID",     type: :string,   encrypted: false },
            { name: :client_secret, label: "Client secret", type: :password, encrypted: true },
            { name: :webhook_id,    label: "Webhook ID",    type: :string,   encrypted: false }
          ]
        end

        # In-page checkout widget descriptor consumed by Payments::WidgetCheckoutComponent.
        # The :card flow mounts PayPal Smart Buttons, which handle both PayPal wallet
        # and card payments — no separate pay button needed from our side.
        def checkout_widget
          {
            controller:         "payments--paypal-buttons",
            value_keys:         %i[client_id paypal_order_id currency],
            renders_pay_button: false,
            supports_save_card: false,
            secured_by:         "PayPal"
          }
        end

        # Pull the tenant's merchant_id from the webhook body. PayPal stamps
        # custom_id on the resource (or inside purchase_units[0]).
        # Runs BEFORE signature verification — routing only, never trusted cryptographically.
        def extract_merchant_id(_headers, body)
          json = notification_payload(body)
          resource = notification_hash(json["resource"])
          if json["event_type"].to_s.start_with?("VAULT.")
            return merchant_id_for_vault_token(notification_id(resource["id"]))
          end

          unit = notification_hash(notification_array(resource["purchase_units"]).first)
          mid = notification_id(resource["custom_id"]) || notification_id(unit["custom_id"])
          return mid if mid.present?

          if json["event_type"] == "PAYMENT.CAPTURE.REFUNDED"
            mid = merchant_id_for_refund(invoice_id: notification_id(resource["invoice_id"]),
                                         refund_id: notification_id(resource["id"]))
            return mid if mid

            related = notification_hash(notification_hash(resource["supplementary_data"])["related_ids"])
            return merchant_id_for_psp_operation(notification_id(related["capture_id"]) || capture_link_id(resource))
          end

          # Dispute webhooks (CUSTOMER.DISPUTE.*) carry no custom_id; resolve the
          # tenant from the disputed capture id (= our payment.psp_transaction_id).
          disputed = notification_hash(notification_array(resource["disputed_transactions"]).first)
          merchant_id_for_psp_operation(notification_id(disputed["seller_transaction_id"]))
        end

        def notification_payload(body)
          payload = parse_notification(body)
          resource = notification_hash(payload["resource"])
          notification_array(resource["purchase_units"]).each { |unit| notification_hash(unit) }
          notification_array(resource["disputed_transactions"]).each { |transaction| notification_hash(transaction) }
          notification_array(resource["links"]).each { |link| notification_hash(link) }
          notification_hash(notification_hash(resource["supplementary_data"])["related_ids"])
          payload
        end

        def merchant_id_for_refund(invoice_id:, refund_id:)
          refunds = Payments::Refund.unscoped_by_tenant.joins(:payment).where(payments: { provider: key })
          refund = refunds.find_by(out_refund_no: invoice_id) if invoice_id.present?
          if refund.nil? && refund_id.present?
            matches = refunds.where(psp_refund_id: refund_id).limit(2).to_a
            refund = matches.first if matches.one?
          end
          merchant_id_for_payment(refund.payment) if refund
        end

        # Routing only: no HTTP request to an unverified notification's link.
        # The Refund representation uses rel=up to link its parent Capture.
        # https://developer.paypal.com/api/payments/v2/captures-refund/
        def capture_link_id(resource)
          link = notification_array(resource["links"]).find { |entry| entry["rel"] == "up" }
          return nil unless link

          uri = URI.parse(notification_id(link["href"]).to_s)
          uri.path.match(%r{\A/v2/payments/captures/([A-Za-z0-9_-]+)\z})&.captures&.first
        rescue URI::InvalidURIError
          nil
        end

        def merchant_id_for_payment(payment)
          return nil unless payment.provider == key && payment.merchant_account_id.present?

          Payments::CredentialResolver.for_payment(customer: payment.customer, payment: payment).merchant_id
        end

        # VAULT.* webhooks name the payment token as resource.id. A billing token's
        # platform MerchantAccount is pinned on the Billing::PaymentMethod that owns
        # its mandate; member tokens resolve through today's tenant credentials.
        # Unknown tokens return nil (routing only).
        def merchant_id_for_vault_token(token_id)
          return nil if token_id.blank?

          payment_method = Payments::PaymentMethod.unscoped_by_tenant.find_by(
            provider: key, psp_payment_method_id: token_id
          )
          return nil unless payment_method
          return Payments::CredentialResolver.call(customer: payment_method.customer, provider: key).merchant_id unless payment_method.billing_token?

          mandate = Payments::Subscription.unscoped_by_tenant.find_by(payment_method_id: payment_method.id, managed_by: "billing")
          method = Billing::PaymentMethod.unscoped_by_tenant.find_by(payments_subscription_id: mandate.id) if mandate
          Payments::MerchantAccount.unscoped_by_tenant.find_by(id: method.merchant_account_id)&.merchant_id if method&.merchant_account_id
        rescue Payments::Errors::CredentialsMissing
          nil
        end

        def event_id(payload)   = payload["id"].presence
        def event_type(payload) = payload["event_type"].presence
      end

      # Create a PayPal Order (CAPTURE intent).
      # Returns { prepay_payload: { paypal_order_id:, client_id:, currency:, intent: } }
      # The browser completes approval via Smart Buttons; capture is triggered by
      # the public status/result query after approval.
      def charge(order:, payment:, flow:, **)
        res = api_post("/v2/checkout/orders", {
          intent: "CAPTURE",
          purchase_units: purchase_units_for(order, payment)
        }, request_id: payment.out_trade_no)
        {
          prepay_payload: {
            paypal_order_id: res["id"],
            client_id:       account.credential(:client_id),
            currency:        order.currency.to_s.upcase,
            intent:          "capture"
          }
        }
      end

      # Poll an Order or capture an APPROVED one server-side.
      #
      # PayPal's recommended server-side capture: when the buyer has approved the
      # order (status APPROVED) but the browser-side onApprove callback did not
      # complete capture, a later status/result query captures server-side.
      def query(payment:)
        # Always use the Order id — psp_transaction_id holds the CAPTURE id after a
        # successful capture, and GET /v2/checkout/orders/<capture_id> would 404.
        id  = payment.prepay_payload["paypal_order_id"].presence || payment.psp_transaction_id
        order = api_get("/v2/checkout/orders/#{id}")

        case order["status"]
        when "COMPLETED"
          query_result(order)
        when "APPROVED"
          # Server-side capture: APPROVED means the buyer authorised but capture
          # was not yet issued. We capture now so the cron loop can close the gap.
          query_result(api_post("/v2/checkout/orders/#{id}/capture", {}, request_id: "#{payment.out_trade_no}-capture"))
        when "VOIDED"
          { status: :closed, psp_transaction_id: id, raw: order }
        else
          { status: :pending, psp_transaction_id: id, raw: order }
        end
      end

      # Issue a partial or full refund against a captured PayPal payment. A
      # refund PayPal already acknowledged is read back, never issued again.
      def refund(payment:, refund:)
        if refund.psp_refund_id.present?
          res = api_get("/v2/payments/refunds/#{refund.psp_refund_id}")
          return { psp_refund_id: res["id"], status: REFUND_STATUSES.fetch(res["status"], :processing), raw: res }
        end

        currency = payment.payment_order.currency
        res = api_post("/v2/payments/captures/#{payment.psp_transaction_id}/refund", {
          amount: {
            value:         amount_value(refund.amount, currency),
            currency_code: currency.to_s.upcase
          },
          # Echoed on PAYMENT.CAPTURE.REFUNDED so we can settle before
          # psp_refund_id is written locally (the webhook can race the create response).
          invoice_id: refund.out_refund_no,
          custom_id: account.merchant_id
        }, request_id: refund.out_refund_no)
        {
          psp_refund_id: res["id"],
          status:        res["status"] == "COMPLETED" ? :succeeded : :processing,
          raw:           res
        }
      end

      # PayPal Order JSON without a capture amount must not settle: older code
      # treated it as "not asserted" and let underpayments through.
      def reported_capture(payload)
        fields = capture_amount_fields(payload)
        currency = fields && reported_currency(fields["currency_code"].presence || "USD")
        capture = payload.dig("purchase_units", 0, "payments", "captures", 0)
        capture = payload unless capture.is_a?(Hash)
        {
          amount: reported_amount(asserted_value(fields), currency: currency),
          currency: currency,
          settled_at: reported_time(capture.is_a?(Hash) ? capture["create_time"] : nil),
          amount_required: true
        }
      end

      # CAPTURE-intent orders have no pre-capture void in this integration.
      # Returning a local :closed would let Charge mark the sibling dead and
      # start another PSP while the PayPal order stays capturable.
      def close(payment:)
        raise Payments::Errors::ApiError.new(
          "PayPal CAPTURE-intent orders cannot be voided before capture", code: "cannot_close"
        )
      end

      # PayPal reconciliation uses the Transaction Search API, which is not
      # implemented in this integration. Use the PayPal dashboard or API directly.
      def download_bill(bill_date:, bill_type:)
        raise Payments::Errors::ApiError.new(
          "PayPal reconciliation uses the Transaction Search API (unsupported in this integration)", code: "unsupported"
        )
      end

      # Verify a PayPal webhook notification via their server-side signature check.
      # Headers arrive canonicalized as "Paypal-Transmission-Id" etc. by WebhookDispatcher.normalize_headers.
      # Raises Payments::Errors::SignatureInvalid when the PSP reports a bad signature.
      #
      # Defence-in-depth: we validate the cert URL origin before forwarding it to
      # PayPal's verify endpoint so an attacker cannot supply an arbitrary cert URL.
      # PayPal also validates server-side, but this is cheap and avoids the round-trip.
      def verify_notification(headers:, body:)
        payload = self.class.notification_payload(body)
        cert_url = headers["Paypal-Cert-Url"].to_s
        begin
          uri = URI.parse(cert_url)
          host = uri.scheme == "https" && uri.userinfo.nil? ? uri.host.to_s : ""
        rescue URI::InvalidURIError
          host = ""
        end
        raise Payments::Errors::SignatureInvalid, "bad cert url" unless host.end_with?(".paypal.com")

        res = api_post("/v1/notifications/verify-webhook-signature", {
          transmission_id:   headers["Paypal-Transmission-Id"],
          transmission_time: headers["Paypal-Transmission-Time"],
          cert_url:          headers["Paypal-Cert-Url"],
          auth_algo:         headers["Paypal-Auth-Algo"],
          transmission_sig:  headers["Paypal-Transmission-Sig"],
          webhook_id:        account.credential(:webhook_id),
          webhook_event:     payload
        })
        raise Payments::Errors::SignatureInvalid, "bad signature" unless res["verification_status"] == "SUCCESS"
        payload
      end

      # PAYMENT.CAPTURE.COMPLETED is the async safety net for captures; the
      # status query (which captures APPROVED orders) is the primary path.
      # Captures echo our out_trade_no as resource.invoice_id.
      def parse_webhook(payload)
        resource = payload["resource"].is_a?(Hash) ? payload["resource"] : {}
        case payload["event_type"]
        when *DISPUTE_EVENTS then [dispute_event(payload, resource)]
        when "PAYMENT.CAPTURE.REFUNDED" then [refund_event(payload, resource)]
        when "PAYMENT.CAPTURE.COMPLETED"
          return [] if resource["invoice_id"].blank?

          fields = capture_amount_fields(resource)
          currency = fields && (fields["currency_code"].presence || "USD")
          [{ kind: :payment, out_trade_no: resource["invoice_id"], state: :succeeded, psp_transaction_id: resource["id"],
             amount: Payments::Money.from_major(asserted_value(fields), currency)&.amount, currency: currency,
             settled_at: notified_time(resource["create_time"]), notify: payload }]
        when "VAULT.PAYMENT-TOKEN.DELETED"
          [{ kind: :payment_method_revoked, psp_payment_method_id: resource["id"], raw: payload }]
        else []
        end
      end

      def start_wallet_setup(reference:, return_url:, cancel_url:)
        json = api_post("/v3/vault/setup-tokens", {
          customer: { merchant_customer_id: reference },
          payment_source: {
            paypal: {
              usage_type: "MERCHANT",
              customer_type: "CONSUMER",
              usage_pattern: "SUBSCRIPTION_PREPAID",
              permit_multiple_payment_tokens: false,
              experience_context: {
                shipping_preference: "NO_SHIPPING",
                return_url: return_url,
                cancel_url: cancel_url
              }
            }
          }
        }, request_id: "setup-#{reference}")
        approve_url = Array(json["links"]).find { |link| link.is_a?(Hash) && link["rel"] == "approve" }&.fetch("href", nil)
        if json["id"].blank? || approve_url.blank?
          raise Payments::Errors::ApiError.new("PayPal setup token is missing an id or approve link",
                                               code: "missing_approve_link", payload: json)
        end

        { setup_id: json["id"], psp_customer_id: json.dig("customer", "id"), approve_url: approve_url }
      end

      def complete_wallet_setup(setup_id:, psp_customer_id:, request_id:)
        token = api_get("/v3/vault/setup-tokens/#{setup_id}")
        remote_customer_id = token.dig("customer", "id")
        if psp_customer_id.present? && remote_customer_id != psp_customer_id
          raise Payments::Errors::TenantMismatch, "PayPal setup token customer does not match the stored customer"
        end

        case token["status"]
        when *APPROVED_SETUP_STATUSES
          payment_token = api_post("/v3/vault/payment-tokens", {
            payment_source: { token: { id: setup_id, type: "SETUP_TOKEN" } }
          }, request_id: request_id)
          { status: :approved, psp_payment_method_id: payment_token["id"],
            psp_customer_id: payment_token.dig("customer", "id") }
        when *PENDING_SETUP_STATUSES
          { status: :pending, psp_payment_method_id: nil, psp_customer_id: remote_customer_id }
        else
          { status: :failed, psp_payment_method_id: nil, psp_customer_id: remote_customer_id }
        end
      end

      def charge_token(order:, payment:, payment_method:)
        order_json = api_post("/v2/checkout/orders", {
          intent: "CAPTURE",
          purchase_units: purchase_units_for(order, payment),
          payment_source: {
            paypal: {
              vault_id: payment_method.psp_payment_method_id,
              stored_credential: {
                payment_initiator: "MERCHANT",
                usage: "SUBSEQUENT",
                usage_pattern: "SUBSCRIPTION_PREPAID"
              }
            }
          }
        }, request_id: payment.out_trade_no)
        charge_token_result(order_json)
      end

      def detach_token(payment_method:)
        http_delete("#{base_url}/v3/vault/payment-tokens/#{payment_method.psp_payment_method_id}",
                    headers: bearer_headers)
        { status: :removed }
      rescue Payments::Errors::ApiError => e
        raise unless e.code.to_i == 404

        { status: :removed }
      end

      def fetch_payment_method(psp_pm_id)
        api_get("/v3/vault/payment-tokens/#{psp_pm_id}")
        { brand: "paypal", last4: nil, exp_month: nil, exp_year: nil }
      end

      # Connectivity check via an OAuth token fetch (raises on bad credentials).
      def ping
        ping_via("PayPal") { access_token }
      end

      register!

      private

      # Capture webhooks nest the amount at the resource root; Order GET/capture
      # responses nest it under purchase_units[0] on the capture.
      def capture_amount_fields(payload)
        fields = payload.dig("purchase_units", 0, "payments", "captures", 0, "amount")
        fields = payload["amount"] unless fields.is_a?(Hash)
        fields.is_a?(Hash) ? fields : nil
      end

      # Only a string or numeric amount counts as asserted.
      def asserted_value(fields)
        value = fields&.dig("value")
        value if value.is_a?(String) || value.is_a?(Numeric)
      end

      # A Refund names its parent Capture (our psp_transaction_id) via the rel=up
      # link or supplementary_data.related_ids.capture_id.
      def refund_event(payload, resource)
        related = resource.dig("supplementary_data", "related_ids")
        capture_id = (related["capture_id"] if related.is_a?(Hash)).presence || self.class.capture_link_id(resource)
        amount = resource["amount"].is_a?(Hash) ? resource["amount"] : {}
        currency = amount["currency_code"]
        { kind: :refund, success: true, out_refund_no: resource["invoice_id"], psp_refund_id: resource["id"],
          settled_at: notified_time(resource["update_time"] || resource["create_time"]), notify: payload,
          assertion: { psp_transaction_id: capture_id, currency: currency,
                       amount: notified_refund_amount(amount["value"], currency, minor_units: false) } }
      end

      # disputed_transactions[].seller_transaction_id is the capture id the
      # payment stored as psp_transaction_id.
      def dispute_event(payload, resource)
        { kind: :dispute, psp_dispute_id: resource["dispute_id"],
          psp_transaction_id: resource.dig("disputed_transactions", 0, "seller_transaction_id"),
          reason: resource["reason"], status: dispute_status(resource), raw: payload,
          amount: Payments::Money.from_major(resource.dig("dispute_amount", "value"), "USD")&.amount || 0 }
      end

      def dispute_status(resource)
        case resource["status"]
        when "UNDER_REVIEW" then "under_review"
        when "RESOLVED"
          case resource.dig("dispute_outcome", "outcome_code")
          when "RESOLVED_SELLER_FAVOUR", "RESOLVED_SELLER_FAVOR" then "won"
          when "RESOLVED_BUYER_FAVOUR", "RESOLVED_BUYER_FAVOR"   then "lost"
          else "closed"
          end
        else "open"
        end
      end

      def definitive_api_rejection?(status:, payload:)
        return false unless payload.is_a?(Hash)
        return true if [401, 403].include?(status) && %w[AUTHENTICATION_FAILURE NOT_AUTHORIZED].include?(payload["name"])
        return false unless [400, 422].include?(status)

        details = payload["details"]
        details.is_a?(Array) && details.any? && details.all? do |detail|
          detail.is_a?(Hash) && NONEXECUTION_ISSUES.include?(detail["issue"])
        end
      end

      # OAuth2 client-credentials token. Memoized per instance — valid for ~9 h;
      # a new gateway instance is constructed per request so no stale-token risk.
      def access_token
        @access_token ||= begin
          client_id     = account.credential(:client_id)
          client_secret = account.credential(:client_secret)
          res = http_post(
            "#{base_url}/v1/oauth2/token",
            body:    URI.encode_www_form("grant_type" => "client_credentials"),
            headers: {
              "Authorization" => "Basic #{Base64.strict_encode64("#{client_id}:#{client_secret}")}",
              "Content-Type"  => "application/x-www-form-urlencoded"
            }
          )
          token = response_json(res.body)["access_token"]
          raise Payments::Errors::CredentialsMissing, "PayPal access token is missing" unless token.is_a?(String) && token.present?

          token
        end
      end

      def base_url
        account.mode == "production" ? "https://api-m.paypal.com" : "https://api-m.sandbox.paypal.com"
      end

      def bearer_headers
        { "Authorization" => "Bearer #{access_token}", "Content-Type" => "application/json" }
      end

      # request_id: PayPal-Request-Id makes create-order / refund idempotent — a
      # retry with the same id returns the original result instead of a duplicate
      # capture/refund. Keyed on our own out_trade_no / out_refund_no by callers.
      def api_post(path, json_hash, request_id: nil)
        headers = bearer_headers
        headers["PayPal-Request-Id"] = request_id if request_id.present?
        post_json("#{base_url}#{path}", body: json_hash.to_json, headers: headers)
      end

      def api_get(path)
        get_json("#{base_url}#{path}", headers: bearer_headers)
      end

      def charge_token_result(order)
        case order["status"]
        when "COMPLETED"
          result = query_result(order)
          result[:status] == :pending ? pending_token_result(order) : result
        when "VOIDED"
          { status: :failed, psp_transaction_id: order["id"], raw: order }
        when "PAYER_ACTION_REQUIRED"
          { status: :requires_action, psp_transaction_id: order["id"], raw: order }
        else
          pending_token_result(order)
        end
      end

      def pending_token_result(order)
        { status: :pending, psp_transaction_id: order["id"], raw: order,
          prepay_payload: { "paypal_order_id" => order["id"] } }
      end

      def query_result(order)
        capture = order.dig("purchase_units", 0, "payments", "captures", 0) || {}
        status = order["status"] == "COMPLETED" ? CAPTURE_STATUSES.fetch(capture["status"], :pending) : :pending
        amount = capture["amount"] || {}
        currency = reported_currency(amount["currency_code"])
        { status: status, psp_transaction_id: capture["id"], raw: order,
          amount: reported_amount(amount["value"], currency: currency), currency: currency,
          settled_at: (reported_time(capture["create_time"]) if status == :succeeded) }
      rescue TypeError, NoMethodError
        raise Payments::Errors::TransportError, "malformed PayPal capture response"
      end

      # Zero-decimal currencies (JPY etc.) carry no fractional part.
      def amount_value(amount, currency)
        Payments::Money.new(amount, currency).decimal_string
      end

      def purchase_units_for(order, payment)
        [
          {
            invoice_id: payment.out_trade_no,
            custom_id:  account.merchant_id,
            amount: {
              currency_code: order.currency.to_s.upcase,
              value:         amount_value(order.amount, order.currency)
            },
            description: order.subject
          }
        ]
      end
    end
  end
end
