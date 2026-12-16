# frozen_string_literal: true

require "csv"
require "json"
require "openssl"

# Force-load the registry so Base subclasses' `register!` calls work even when
# autoloaded out of order.
require_relative "../gateways"

module Payments
  module Gateways
    # Abstract base class for a payment gateway integration. Subclasses must:
    #
    #   - declare a stable `key` (e.g. "alipay") used as Payments::MerchantAccount#provider
    #   - declare a human-readable `display_name`
    #   - declare `credential_fields` — vendor-specific credential fields the
    #     Settings UI should render. Stored encrypted inside MerchantAccount#credentials.
    #     Each is `{ name:, label:, type: (:string|:password|:text), encrypted: bool, optional: bool }`.
    #     `optional: true` is ignored by MerchantAccount#configured?.
    #   - declare `supported_flows` — subset of [:qr, :h5, :jsapi]
    #   - implement the API surface used by Payments::Activities::*:
    #       charge / query / refund / close / subscribe /
    #       cancel_subscription / charge_subscription /
    #       download_bill / verify_notification
    #   - implement `extract_merchant_id(headers, body)` — used by the
    #     webhook dispatcher to route a vendor callback to the right tenant
    #     before signature verification runs.
    #   - call `register!` at the end of the class body.
    #
    # See Payments::Gateways::Alipay / WechatPay for reference implementations.
    class Base
      # PSP calls must never hang a request thread: connect fast, allow slower
      # reads for bill downloads and slow acquirer responses.
      OPEN_TIMEOUT = 5
      READ_TIMEOUT = 30

      class << self
        def key
          raise NotImplementedError, "#{name} must declare .key"
        end

        def display_name
          raise NotImplementedError, "#{name} must declare .display_name"
        end

        # Array of `{ name:, label:, type:, encrypted:, optional: }`. Encrypted values
        # are stored inside the JSON credentials blob and never round-trip back to
        # the form (placeholder shown instead). `optional: true` fields are not
        # required for MerchantAccount#configured?.
        def credential_fields
          []
        end

        # Subset of [:qr, :h5, :jsapi, :card]. Used by FlowSelector to decide which
        # paths are even valid for this gateway. Card processors declare only
        # [:card]; China gateways declare [:qr, :h5, :jsapi].
        def supported_flows
          %i[qr h5 jsapi]
        end

        # Subset of [:one_time, :recurring, :tokenized_cards, :refunds,
        # :reconciliation, :webhooks]. Drives Settings UI badges and feature
        # guards. :tokenized_cards means saved, merchant-chargeable payment
        # tokens of any kind (cards or wallets).
        def capabilities
          %i[one_time refunds webhooks]
        end

        # Whether #vault_card saves cards through a hosted setup flow; gates
        # "save this card" at checkout and member card vaulting.
        def vaults_cards? = false

        # ISO 4217 lowercase codes this gateway can transact in.
        def supported_currencies
          %w[cny]
        end

        # IANA zone the PSP's settlement day (bill_date) is cut in.
        def settlement_timezone = "UTC"

        # How long a committed financial write's idempotency key remains
        # replayable at the PSP. Nil means the gateway does not retain keys.
        def idempotency_window = nil

        # How long a committed refund's idempotency key remains replayable.
        def refund_replay_window = nil

        def parse_bill(csv)
          CSV.parse(csv.to_s, headers: true).map(&:to_h)
        end

        # What a PSP payload (query result or notification) says was captured:
        # { amount:, currency:, settled_at: }. Pure parsing; needs no credentials.
        def reported_capture(payload)
          new(account: nil).reported_capture(payload.is_a?(Hash) ? payload : {})
        end

        # Per-gateway parser of incoming webhook bodies. Must return the
        # tenant-scoped merchant_id used to look up the right MerchantAccount,
        # without trusting the body cryptographically (verify_notification is
        # what does that, *after* the credential row is loaded).
        def extract_merchant_id(_headers, _body)
          raise NotImplementedError, "#{name} must implement .extract_merchant_id"
        end

        # Routes webhooks that echo no merchant id (disputes, async refunds)
        # through the PSP operation id we stored as a payment's psp_transaction_id.
        def merchant_id_for_psp_operation(psp_transaction_id)
          Payments::CredentialResolver.for_psp_operation(provider: key, psp_transaction_id: psp_transaction_id)&.merchant_id
        end

        # Stable, PSP-assigned unique id for a verified notification, used by the
        # WebhookDispatcher as the event-level dedup key. Return nil when the
        # gateway's payload has no such id (dedup is then skipped; the per-payment
        # terminal-state check still guards replays).
        def event_id(_verified_payload) = nil

        # Human/audit label for the event (Stripe type, PayPal/WeChat event_type,
        # Alipay trade_status). Best-effort; nil is acceptable.
        def event_type(_verified_payload) = nil

        # In-page checkout widget descriptor for gateways whose :card-style flow mounts
        # a hosted JS widget (Stripe Payment Element, PayPal Smart Buttons). Returns nil
        # for redirect/QR gateways. Consumed by Payments::WidgetCheckoutComponent.
        def checkout_widget = nil

        # Parsing is only a routing/shape boundary, never signature verification.
        # JSON null/arrays and malformed nested containers must become a 400 at
        # WebhooksController, not a raw Ruby exception before verification.
        def parse_notification(body)
          payload = JSON.parse(body.to_s)
          raise Payments::Errors::SignatureInvalid, "notification must be a JSON object" unless payload.is_a?(Hash)

          payload
        rescue JSON::ParserError
          raise Payments::Errors::SignatureInvalid, "malformed notification JSON"
        end

        def notification_hash(value)
          return {} if value.nil?
          return value if value.is_a?(Hash)

          raise Payments::Errors::SignatureInvalid, "notification field must be an object"
        end

        def notification_array(value)
          return [] if value.nil?
          return value if value.is_a?(Array)

          raise Payments::Errors::SignatureInvalid, "notification field must be an array"
        end

        def notification_id(value)
          return nil if value.nil?
          return value.presence if value.is_a?(String)

          raise Payments::Errors::SignatureInvalid, "notification identifier must be a string"
        end

        # Per-account readiness for recurring. Gateways may override.
        def recurring_ready?(account) = capabilities.include?(:recurring)

        # How a member authorizes recurring charges: :card_vault, :wallet,
        # :pay_and_sign. nil = this gateway has no member recurring flow.
        def member_recurring_flow = nil

        def recurring_cycles = Payments::Subscription::CYCLES

        # nil = unlimited live payments-managed agreements per member.
        def live_agreements_per_member = nil

        # Whether the browser may be sent to +url+ (approval, signing or H5 checkout pages).
        def redirect_url_allowed?(_url) = false

        private def https_destination?(url, hosts:, path: nil)
          return false unless url.is_a?(String)

          uri = URI.parse(url)
          uri.scheme == "https" && hosts.include?(uri.host) && uri.port == 443 && uri.userinfo.nil? &&
            uri.fragment.nil? && (path.nil? || uri.path == path)
        rescue URI::InvalidURIError
          false
        end

        # nil => controller answers `head :ok`; otherwise `{ body:, content_type: }`.
        def notification_ack(_body) = nil

        def register!
          Payments::Gateways.register(self)
        end
      end

      def initialize(account:)
        @account = account
      end

      # Every gateway receives the same keywords; declare the ones you use and
      # absorb the rest with `**`.
      def charge(order:, payment:, flow:, openid: nil, save_card: false, user: nil, client_ip: nil)
        raise NotImplementedError
      end
      def query(payment:);                              raise NotImplementedError; end
      def refund(payment:, refund:);                    raise NotImplementedError; end
      def close(payment:);                              raise NotImplementedError; end
      def subscribe(subscription:);                     raise NotImplementedError; end
      def cancel_subscription(subscription:);           raise NotImplementedError; end
      def charge_subscription(subscription:, payment:); raise NotImplementedError; end
      def download_bill(bill_date:, bill_type:);        raise NotImplementedError; end
      def verify_notification(headers:, body:);         raise NotImplementedError; end

      # Tokenization API — default raises NotImplementedError; overridden by
      # card-capable gateways (e.g. Stripe).
      def vault_card(user:, return_url:);                    raise NotImplementedError; end
      def detach_token(payment_method:);                     raise NotImplementedError; end
      def resume_setup_intent(setup_intent_id:);             nil; end
      def cancel_setup_intent(setup_intent_id:);             nil; end
      def charge_token(order:, payment:, payment_method:);   raise NotImplementedError; end
      def fetch_payment_method(psp_pm_id);                   raise NotImplementedError; end

      def start_wallet_setup(reference:, return_url:, cancel_url:)
        raise NotImplementedError
      end

      def complete_wallet_setup(setup_id:, psp_customer_id:, request_id:)
        raise NotImplementedError
      end

      def sign_with_payment(order:, payment:, subscription:, flow:, openid: nil, client_ip: nil)
        raise NotImplementedError
      end

      def query_agreement(subscription:)
        raise NotImplementedError
      end

      def reported_capture(_payload)
        { amount: nil, currency: nil, settled_at: nil }
      end

      # Turns a verified notification into the plain-hash events that
      # Payments::Activities::HandleWebhook applies; unknown events return []:
      #   { kind: :payment, out_trade_no:, state: (:succeeded | :closed | :failed | :retry | nil),
      #     psp_transaction_id:, amount:, currency:, settled_at:, notify:, reason:,
      #     card_setup: (optional :card_setup event) }
      #   { kind: :refund, success:, out_refund_no:, psp_refund_id:, settled_at:, notify:,
      #     assertion: { out_trade_no:, psp_transaction_id:, amount:, currency: } }
      #   { kind: :dispute, psp_dispute_id:, psp_transaction_id:, reason:, status:, raw:,
      #     amount: (major units) or amount_minor: (minor units of the payment's currency) }
      #   { kind: :card_setup, setup_intent_id:, psp_customer_id:, psp_payment_method_id:, raw: }
      #   { kind: :agreement, agreement_code:, psp_agreement_id:, state: (:signed | :terminated),
      #     payer_ref:, plan_ref:, at:, raw: }
      #   { kind: :payment_method_revoked, psp_payment_method_id:, raw: }
      # A nil amount/currency means "not asserted"; state nil is non-terminal.
      def parse_webhook(_payload); raise NotImplementedError; end

      # Lightweight connectivity check for the admin "Test connection" button.
      # Returns { ok: Boolean, message: String, verified_at: Time }.
      # Default: no-op success (for gateways that lack a cheap ping endpoint).
      # Card gateways (e.g. Stripe) override this to call a real API endpoint.
      def ping
        { ok: true, message: I18n.t("comp_payments.test_connection.ping_assumed_ok"), verified_at: Time.current }
      end

      protected

      # Shared connectivity-probe wrapper for card gateways whose ping is "call a
      # cheap endpoint; ApiError/TransportError means not-ok". Maps the outcome to
      # the standard { ok:, message:, verified_at: } hash so Stripe/PayPal (and any
      # future card PSP) don't each re-implement the same three-branch rescue.
      def ping_via(label)
        yield
        { ok: true, message: I18n.t("comp_payments.test_connection.ping_success", label: label),
          verified_at: Time.current }
      rescue Payments::Errors::ApiError, Payments::Errors::CredentialsMissing
        { ok: false, message: I18n.t("comp_payments.test_connection.ping_api_error", label: label),
          verified_at: Time.current }
      rescue Payments::Errors::TransportError
        { ok: false, message: I18n.t("comp_payments.test_connection.ping_network_error"),
          verified_at: Time.current }
      end

      attr_reader :account

      # Canonical PSP notification (webhook) URL for this gateway. Tenants may
      # override it per-account via notify_url_override (public https only —
      # anything else falls back); otherwise we build the standard route. Shared by every gateway whose PSP
      # pushes asynchronous callbacks (Alipay, WeChat Pay, ...).
      def notify_url
        override = account.notify_url_override
        return override if override.present? && Payments::NotifyUrl.acceptable?(override)

        Rails.application.routes.url_helpers.payments_webhook_url(
          **canonical_url_options, provider: self.class.key
        )
      end

      # Shopper-facing result URL the PSP should return to after an H5/WAP cashier.
      def result_url(payment)
        Rails.application.routes.url_helpers.payment_result_url(
          **canonical_url_options,
          customer_id: payment.customer_id,
          payment_id: payment.out_trade_no
        )
      end

      def canonical_url_options
        CanonicalUrlOptions.validate(Rails.application.default_url_options, production: Rails.env.production?)
      rescue ArgumentError
        raise Payments::Errors::CredentialsMissing, "invalid canonical application URL configuration"
      end

      # Transport goes through OutboundHttp (the app-level Faraday wrapper);
      # this layer only owns the payments-specific error mapping.
      def http_post(url, body:, headers: {})
        do_request(:post, url, body: body, headers: headers)
      end

      def http_get(url, headers: {})
        do_request(:get, url, headers: headers)
      end

      def http_delete(url, headers: {})
        do_request(:delete, url, headers: headers)
      end

      # JSON convenience over the transport layer: issue the request and parse the
      # response body as JSON. Body encoding (form vs JSON) and auth/signature
      # headers stay the caller's concern — this only removes the repeated
      # JSON response parsing duplicated across every gateway.
      def post_json(url, body:, headers: {})
        response_json(http_post(url, body: body, headers: headers).body)
      end

      def get_json(url, headers: {})
        response_json(http_get(url, headers: headers).body)
      end

      def do_request(method, url, body: nil, headers: {})
        res = OutboundHttp.request(method, url, headers: headers, body: body,
                                   open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT)
        return res if res.success? || res.redirect?

        # A server error or throttled/conflicting write does not prove the PSP
        # did not execute it. Keep the caller's financial idempotency key alive.
        if method == :post && Payments::Errors.uncertain_http_status?(res.code)
          raise Payments::Errors::TransportError, "uncertain PSP write (HTTP #{res.code})"
        end

        payload = safe_json(res.body)
        raise Payments::Errors::ApiError.new("HTTP #{res.code} from #{URI(url).host}",
                                             code: res.code, payload: payload,
                                             definitive: definitive_api_rejection?(status: res.code.to_i, payload: payload))
      rescue OutboundHttp::TransportError => e
        raise Payments::Errors::TransportError, e.message
      rescue OutboundHttp::InvalidRequestError
        raise Payments::Errors::CredentialsMissing, "invalid gateway URL or request configuration"
      end

      # A provider may positively identify non-execution. The shared HTTP layer
      # cannot infer it from an arbitrary client-error status/body.
      def definitive_api_rejection?(status:, payload:)
        false
      end

      def response_json(body)
        payload = JSON.parse(body.to_s)
        raise Payments::Errors::TransportError, "PSP response must be a JSON object" unless payload.is_a?(Hash)

        payload
      rescue JSON::ParserError
        raise Payments::Errors::TransportError, "malformed PSP response JSON"
      end

      def rsa_key(pem, private_key: false)
        key = OpenSSL::PKey::RSA.new(pem.to_s)
        if private_key && !key.private?
          raise Payments::Errors::CredentialsMissing, "gateway signing key must be a private RSA key"
        end
        key
      rescue OpenSSL::OpenSSLError, ArgumentError, TypeError
        raise Payments::Errors::CredentialsMissing, "invalid gateway RSA key configuration"
      end

      def rsa_sign(message)
        rsa_key(account.credential(:private_key_pem), private_key: true)
          .sign(OpenSSL::Digest::SHA256.new, message)
      rescue OpenSSL::OpenSSLError
        raise Payments::Errors::CredentialsMissing, "invalid gateway RSA signing configuration"
      end

      def verify_rsa_signature!(key:, signature:, message:)
        return if key.verify(OpenSSL::Digest::SHA256.new, signature, message)

        raise Payments::Errors::SignatureInvalid, "invalid notification signature"
      rescue OpenSSL::OpenSSLError
        raise Payments::Errors::SignatureInvalid, "invalid notification signature"
      end

      # Optional normalized Query fields: major-unit BigDecimal, upper-case
      # currency and PSP settlement Time. Missing assertions stay nil; never
      # substitute wall-clock now or a locally expected currency here.
      def reported_amount(value, currency:, minor_units: false)
        return nil if value.nil? || currency.blank?

        if minor_units
          unless value.is_a?(Integer) || (value.is_a?(String) && value.match?(/\A\d+\z/))
            raise ArgumentError
          end
          money = Payments::Money.from_smallest_unit(value, currency)
        else
          money = Payments::Money.from_major(value, currency)
        end
        raise ArgumentError unless money&.amount&.finite?

        money.amount
      rescue ArgumentError, TypeError
        raise Payments::Errors::TransportError, "invalid PSP amount assertion"
      end

      def reported_currency(value)
        return nil if value.nil?
        return value.upcase if value.is_a?(String) && value.match?(/\A[A-Za-z]{3}\z/)

        raise Payments::Errors::TransportError, "invalid PSP currency assertion"
      end

      def reported_time(value, zone: Time.zone)
        return nil if value.blank?

        zone.parse(value.to_s) || raise(ArgumentError)
      rescue ArgumentError, TypeError
        raise Payments::Errors::TransportError, "invalid PSP settlement timestamp"
      end

      def safe_json(str)
        JSON.parse(str.to_s)
      rescue JSON::ParserError
        { "raw" => str.to_s }
      end

      # Webhook settlement time. Lenient by design: a malformed time on a
      # verified notification must not drive the PSP into a retry storm, so it
      # falls back to now. `zone:` serves PSPs whose strings carry no offset.
      def notified_time(value, zone: Time.zone)
        return Time.zone.now if value.blank?

        zone.parse(value.to_s) || Time.zone.now
      rescue ArgumentError
        Time.zone.now
      end

      def notified_unix_time(value)
        value.present? ? Time.zone.at(value.to_i) : Time.zone.now
      end

      # Strict refund amount: minor units must be an Integer, major units a
      # decimal string/number. Anything else is "not asserted" (nil).
      def notified_refund_amount(value, currency, minor_units:)
        return nil unless currency.is_a?(String) && currency.present?

        if minor_units
          Payments::Money.from_smallest_unit(value, currency)&.amount if value.is_a?(Integer)
        elsif value.is_a?(String) || value.is_a?(Numeric)
          Payments::Money.from_major(value, currency)&.amount
        end
      rescue ArgumentError
        nil
      end
    end
  end
end
