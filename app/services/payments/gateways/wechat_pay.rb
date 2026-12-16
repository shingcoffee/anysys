# frozen_string_literal: true

require "openssl"
require "base64"
require "securerandom"
require "json"
require "digest"

module Payments
  module Gateways
    # WeChat Pay (China) — APIv3, RSA-SHA256 request signing.
    #
    # The APIv3 envelope (Authorization token, notification verification,
    # JSAPI re-signing) is intentionally hand-rolled on stdlib OpenSSL:
    # `wx_pay` targets the retired APIv2 (XML + MD5), and the community v3
    # gems are low-maintenance single-maintainer projects with no multi-tenant
    # credential support. Transport goes through OutboundHttp (Faraday).
    class WechatPay < Base
      include NotificationCrypto
      include PapayV2

      HOST = "https://api.mch.weixin.qq.com"
      H5_CHECKOUT_HOSTS = %w[wx.tenpay.com].freeze
      NONEXECUTION_CODES = %w[PARAM_ERROR SIGN_ERROR MCH_NOT_EXISTS RESOURCE_NOT_EXISTS ORDER_NOT_EXIST NOT_ENOUGH].freeze
      # Genuine notifications are a few KB; cap them before parsing or any key work.
      MAX_NOTIFICATION_BYTES = 64.kilobytes
      MAX_ROUTING_CANDIDATES = 50
      # WeChat docs require notifications to be rejected if older than ~5
      # minutes; without freshness, an attacker who once captured a
      # validly-signed body can replay it indefinitely.
      NOTIFICATION_FRESHNESS_WINDOW = 5.minutes
      V2_NOTIFICATION_ACK = {
        body: "<xml><return_code><![CDATA[SUCCESS]]></return_code><return_msg><![CDATA[OK]]></return_msg></xml>",
        content_type: "application/xml"
      }.freeze
      CHARGE_PATHS = {
        qr: "/v3/pay/transactions/native", h5: "/v3/pay/transactions/h5", jsapi: "/v3/pay/transactions/jsapi"
      }.freeze
      # REFUND (转入退款) means the payment was captured and later refunded.
      QUERY_TRADE_STATES = {
        "SUCCESS" => :succeeded, "REFUND" => :succeeded, "NOTPAY" => :pending, "USERPAYING" => :pending,
        "CLOSED" => :closed, "REVOKED" => :closed
      }.freeze
      REFUND_STATUSES = { "SUCCESS" => :succeeded, "PROCESSING" => :processing, "CLOSED" => :failed, "ABNORMAL" => :failed }.freeze
      # Refund results arrive as their own event_type carrying
      # resource.out_refund_no, never as a payment trade_state of "REFUND".
      REFUND_EVENTS = %w[REFUND.SUCCESS REFUND.ABNORMAL REFUND.CLOSED].freeze
      TRADE_STATES = { "SUCCESS" => :succeeded, "CLOSED" => :closed, "REVOKED" => :closed }.freeze

      class << self
        def key          = "wechat_pay"
        def display_name = "WeChat Pay (China)"

        def credential_fields
          [
            { name: :appid,                   label: "App ID (official account / mini program)", type: :string,   encrypted: false },
            { name: :api_key_v3,              label: "APIv3 key",                       type: :password, encrypted: true },
            { name: :private_key_pem,         label: "Merchant private key (PEM)",      type: :text, encrypted: true },
            { name: :platform_public_key_pem, label: "WeChat Pay platform public key",  type: :text, encrypted: true },
            { name: :wechat_cert_serial,      label: "Merchant cert serial",            type: :string,   encrypted: false },
            { name: :api_key_v2,              label: "APIv2 key (periodic deduction)",  type: :password, encrypted: true, optional: true },
            { name: :papay_plan_id,           label: "Periodic deduction plan ID",      type: :string,   encrypted: false, optional: true }
          ]
        end

        def supported_flows = %i[qr h5 jsapi]

        # The H5 (MWEB) checkout page is the only place the browser is sent.
        def redirect_url_allowed?(url) = https_destination?(url, hosts: H5_CHECKOUT_HOSTS)

        # WeChat implements one-time charge, APIv2 periodic deduction (papay),
        # refunds, downloadable settlement bills, and async notifications.
        def capabilities = %i[one_time recurring billing_agreements refunds reconciliation webhooks]

        def recurring_ready?(account)
          account&.credential(:api_key_v2).present? && account.credential(:papay_plan_id).to_s.match?(/\A\d+\z/)
        end

        def member_recurring_flow = :pay_and_sign
        def recurring_cycles = %w[monthly]
        def live_agreements_per_member = 1

        def settlement_timezone = "Asia/Shanghai"

        def jsapi_user_agent_pattern = /MicroMessenger/i

        def extract_merchant_id(headers, body)
          payload = notification_payload(body)
          return payload["mch_id"].to_s if v2_notification?(payload)

          resource = notification_hash(payload["resource"])
          mchid = notification_id(resource["mchid"]) || notification_id(payload["mchid"])
          return mchid if mchid.present?
          return "" if resource["ciphertext"].blank?

          merchant_id_from_signature(headers, body)
        end

        def notification_payload(body)
          if body.to_s.bytesize > MAX_NOTIFICATION_BYTES
            raise Payments::Errors::SignatureInvalid, "notification body too large"
          end
          if ProtocolV2.xml?(body)
            return ProtocolV2.parse(body, error: Payments::Errors::SignatureInvalid)
          end

          payload = parse_notification(body)
          resource = notification_hash(payload["resource"])
          notification_hash(resource["amount"])
          payload
        end

        def notification_ack(body)
          return V2_NOTIFICATION_ACK if ProtocolV2.xml?(body)

          nil
        end

        # WeChat v3 keeps mchid inside the encrypted resource. Platform
        # certificates (and their Wechatpay-Serial) are WeChat's own and may be
        # shared by every merchant, so a verified signature authenticates the
        # body but does not name its merchant. Routing therefore RSA-verifies
        # against a bounded set of candidates first, and only accounts whose
        # platform key verified may try their APIv3 key: the owner is the one
        # whose key opens the AEAD envelope. No APIv3 key touches
        # unauthenticated ciphertext.
        def merchant_id_from_signature(headers, body)
          return "" unless fresh_signature_headers?(headers)

          candidates = routing_candidates.map { |acc| new(account: acc) }
          signers = candidates.select { |gw| gw.signed_by_platform?(headers, body, network: false) }
          if signers.empty? && signature_serial(headers).present?
            signers = candidates.select { |gw| gw.signed_by_platform?(headers, body, network: true) }
          end

          payload = notification_payload(body)
          signers.lazy.filter_map { |gw| gw.resource_owner_id(payload) }.first.to_s
        end

        def fresh_signature_headers?(headers)
          signature_header(headers, "Signature").present? && signature_header(headers, "Nonce").present? &&
            fresh_timestamp?(signature_header(headers, "Timestamp"))
        end

        def signature_header(headers, name) = headers["Wechatpay-#{name}"] || headers["wechatpay-#{name.downcase}"]

        def signature_serial(headers) = signature_header(headers, "Serial").to_s

        def fresh_timestamp?(value)
          (Time.now.to_i - Integer(value.to_s, 10)).abs <= NOTIFICATION_FRESHNESS_WINDOW.to_i
        rescue ArgumentError
          false
        end

        def event_id(payload)
          mch_id = payload["mch_id"]
          return "v2:contract:#{mch_id}:#{payload["contract_id"]}:#{payload["change_type"]}" if payload["change_type"].present?
          if v2_notification?(payload) && payload["out_trade_no"].present?
            return "v2:pay:#{mch_id}:#{payload["out_trade_no"]}:#{payload["result_code"]}:#{payload["err_code"]}"
          end

          payload["id"].presence
        end

        def event_type(payload) = payload["event_type"].presence || payload["change_type"].presence

        private

        def v2_notification?(payload)
          payload.is_a?(Hash) && payload.key?("return_code")
        end

        def routing_candidates
          Payments::MerchantAccount.unscoped_by_tenant.where(provider: key)
            .where.not("merchant_id LIKE ?", "unset-%")
            .in_order_of(:status, Payments::MerchantAccount::STATUSES).order(:id)
            .limit(MAX_ROUTING_CANDIDATES).to_a
        end
      end

      def charge(order:, payment:, flow:, openid: nil, client_ip: nil, **)
        path, body = build_charge(order, payment, flow, openid, client_ip)
        json = v3_post(path, body)
        prepay =
          case flow
          when :qr then { code_url: json["code_url"] }
          when :h5 then { h5_url: json["h5_url"] }
          else          jsapi_params(json["prepay_id"]) # :jsapi (flow already validated by build_charge)
          end
        { prepay_payload: prepay }
      end

      def query(payment:)
        return v2_query(payment) if v2_order?(payment)

        json = v3_get("/v3/pay/transactions/out-trade-no/#{payment.out_trade_no}?mchid=#{account.merchant_id}")
        amount = json["amount"] || {}
        raise Payments::Errors::TransportError, "malformed WeChat amount assertion" unless amount.is_a?(Hash)

        currency = reported_currency(amount["currency"])
        {
          status: QUERY_TRADE_STATES.fetch(json["trade_state"], :failed),
          psp_transaction_id: json["transaction_id"],
          raw: json,
          currency: currency,
          amount: reported_amount(amount["total"], currency: currency, minor_units: true),
          settled_at: reported_time(json["success_time"])
        }
      end

      def refund(payment:, refund:)
        json = v3_post("/v3/refund/domestic/refunds", {
          out_trade_no: payment.out_trade_no,
          out_refund_no: refund.out_refund_no,
          amount: { refund: fen(refund.amount), total: fen(payment.amount), currency: "CNY" },
          reason: refund.reason
        })
        { psp_refund_id: json["refund_id"], status: REFUND_STATUSES.fetch(json["status"], :processing), raw: json }
      end

      def close(payment:)
        return v2_close(payment) if v2_order?(payment)

        v3_post("/v3/pay/transactions/out-trade-no/#{payment.out_trade_no}/close", { mchid: account.merchant_id },
                parse: false)
        { status: :closed }
      end

      def subscribe(subscription:)
        { status: :pending_sign }
      end

      def download_bill(bill_date:, bill_type:)
        json = v3_get("/v3/bill/tradebill?bill_date=#{bill_date.strftime('%Y-%m-%d')}&bill_type=#{bill_type.upcase}")
        uri = bill_download_uri(json["download_url"])
        # The token in download_url is not a substitute for APIv3 authorization.
        # Sign the exact escaped path + query returned by the bill application.
        # https://pay.weixin.qq.com/doc/v3/merchant/4012791868
        dl = http_get(uri.to_s, headers: auth_headers("GET", uri.request_uri, ""))
        verify_bill_hash!(dl.body, json)
        parsed = BillParser.call(dl.body)
        { csv: dl.body, rows: parsed.records,
          raw_summary: json.merge("bill_summary" => parsed.summary) }
      end

      def reported_capture(payload)
        return v2_reported_capture(payload) if v2_capture_payload?(payload)

        total = payload.dig("resource", "amount", "total") || payload.dig("amount", "total")
        currency_code = payload.dig("amount", "currency") || payload.dig("resource", "amount", "currency")
        currency = reported_currency(currency_code.presence || (total.nil? ? nil : "CNY"))
        {
          amount: reported_amount(total, currency: currency || "CNY", minor_units: true),
          currency: currency,
          settled_at: reported_time(payload["success_time"] || payload.dig("resource", "success_time"))
        }
      end

      def verify_notification(headers:, body:)
        return verify_v2_notification(body) if ProtocolV2.xml?(body)

        payload = self.class.notification_payload(body)
        verify_platform_signature!(headers, body)
        decrypt_resource(payload)
      end

      def parse_webhook(payload)
        return parse_v2_webhook(payload) if payload["return_code"].present? || payload["change_type"].present?
        return [refund_event(payload)].compact if REFUND_EVENTS.include?(payload["event_type"])

        out_trade_no = payload["out_trade_no"] || payload.dig("resource", "out_trade_no")
        return [] unless out_trade_no

        state = TRADE_STATES[payload["trade_state"] || payload.dig("resource", "trade_state")]
        total = payload.dig("resource", "amount", "total") || payload.dig("amount", "total")
        [{ kind: :payment, out_trade_no: out_trade_no, state: state,
           psp_transaction_id: payload["transaction_id"] || payload.dig("resource", "transaction_id"),
           amount: (Payments::Money.from_smallest_unit(total, "CNY")&.amount if state == :succeeded),
           currency: nil,
           settled_at: notified_time(payload.dig("resource", "success_time") || payload["success_time"]),
           notify: payload }]
      end

      register!

      private

      def fen(amount) = Payments::Money.new(amount, "CNY").smallest_unit

      def v3_get(path)
        get_json(HOST + path, headers: auth_headers("GET", path, ""))
      end

      # APIv3 signs the request body byte for byte, so serialize it once.
      def v3_post(path, body, parse: true)
        json = body.to_json
        response = http_post(HOST + path, body: json, headers: auth_headers("POST", path, json))
        parse ? response_json(response.body) : response
      end

      def build_charge(order, payment, flow, openid, client_ip)
        path = CHARGE_PATHS.fetch(flow) { raise ArgumentError, "unsupported WeChat Pay flow: #{flow.inspect}" }
        body = {
          appid: account.credential(:appid),
          mchid: account.merchant_id,
          description: order.subject,
          out_trade_no: payment.out_trade_no,
          notify_url: notify_url,
          amount: { total: fen(order.amount), currency: "CNY" }
        }
        body[:payer] = { openid: openid } if flow == :jsapi && openid
        if flow == :h5
          body[:scene_info] = {
            payer_client_ip: client_ip.to_s.presence || "127.0.0.1",
            h5_info: { type: "Wap" }
          }
        end
        [path, body]
      end

      def auth_headers(method, path, body)
        ts    = Time.now.to_i.to_s
        nonce = SecureRandom.hex(16)
        signing_string = "#{method}\n#{path}\n#{ts}\n#{nonce}\n#{body}\n"
        signature = Base64.strict_encode64(rsa_sign(signing_string))
        token = %Q(mchid="#{account.merchant_id}",serial_no="#{account.credential(:wechat_cert_serial)}",nonce_str="#{nonce}",timestamp="#{ts}",signature="#{signature}")
        {
          "Authorization" => "WECHATPAY2-SHA256-RSA2048 #{token}",
          "Content-Type"  => "application/json",
          "Accept"        => "application/json"
        }
      end

      def jsapi_params(prepay_id)
        appid = account.credential(:appid)
        ts    = Time.now.to_i.to_s
        nonce = SecureRandom.hex(16)
        package = "prepay_id=#{prepay_id}"
        signing = "#{appid}\n#{ts}\n#{nonce}\n#{package}\n"
        sig = Base64.strict_encode64(rsa_sign(signing))
        { appId: appid, timeStamp: ts, nonceStr: nonce, package: package, signType: "RSA", paySign: sig }
      end

      def definitive_api_rejection?(status:, payload:)
        [400, 401, 403, 404].include?(status) && payload.is_a?(Hash) && NONEXECUTION_CODES.include?(payload["code"])
      end

      # Domestic refund notifications carry amount.refund in fen and omit the
      # currency, which is always CNY.
      def refund_event(payload)
        res = payload["resource"] || {}
        status = res["refund_status"]
        return if res["out_refund_no"].blank? || !%w[SUCCESS ABNORMAL CLOSED].include?(status)

        amount = res["amount"].is_a?(Hash) ? res["amount"] : {}
        currency = amount["currency"].presence || "CNY"
        { kind: :refund, success: status == "SUCCESS", out_refund_no: res["out_refund_no"],
          psp_refund_id: res["refund_id"], settled_at: notified_time(res["success_time"]), notify: payload,
          assertion: { out_trade_no: res["out_trade_no"], psp_transaction_id: res["transaction_id"], currency: currency,
                       amount: notified_refund_amount(amount["refund"], currency, minor_units: true) } }
      end

      def bill_download_uri(value)
        uri = URI.parse(value.to_s)
        unless uri.scheme == "https" && %w[api.mch.weixin.qq.com api2.mch.weixin.qq.com].include?(uri.host) &&
               uri.port == 443 && uri.userinfo.nil? && uri.fragment.nil? && uri.path == "/v3/billdownload/file"
          raise URI::InvalidURIError
        end
        uri
      rescue URI::InvalidURIError
        raise Payments::Errors::ApiError.new("invalid WeChat bill download URL", code: "invalid_bill")
      end

      def verify_bill_hash!(body, metadata)
        return if metadata["hash_value"].blank?

        unless metadata["hash_type"] == "SHA1" && Digest::SHA1.hexdigest(body) == metadata["hash_value"].to_s.downcase
          raise Payments::Errors::TransportError, "WeChat bill checksum mismatch"
        end
      end
    end
  end
end
