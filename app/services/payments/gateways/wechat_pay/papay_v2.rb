# frozen_string_literal: true

require "securerandom"

module Payments
  module Gateways
    class WechatPay
      # Periodic deduction (papay), which WeChat offers only on APIv2 (XML +
      # MD5): pay-and-sign, deductions, contract query/termination, order
      # query/close for those payments, and their XML notifications.
      module PapayV2
        V2_TIMEZONE = "Asia/Shanghai"
        V2_ORDER_OPERATIONS = %w[sign_with_payment charge_subscription].freeze
        V2_TRADE_TYPES = { qr: "NATIVE", h5: "MWEB", jsapi: "JSAPI" }.freeze
        V2_TRADE_STATES = {
          "SUCCESS" => :succeeded, "REFUND" => :succeeded,
          "ACCEPT" => :pending, "NOTPAY" => :pending, "USERPAYING" => :pending,
          "CLOSED" => :closed, "REVOKED" => :closed
        }.freeze
        V2_QUERY_NONEXECUTION = %w[ORDERNOTEXIST].freeze
        V2_CLOSE_NONEXECUTION = %w[SIGNERROR REQUIRE_POST_METHOD XML_FORMAT_ERROR].freeze
        V2_PAPAYAPPLY_NONEXECUTION = %w[PARAM_ERROR SIGN_ERROR APPID_MCHID_NOT_MATCH INVALID_REQUEST].freeze
        V2_QUERYCONTRACT_NONEXECUTION = ["SIGN_ERROR", "PARAMETER FAIL", "XML FAIL", "RESULT NULL"].freeze
        V2_DELETECONTRACT_NONEXECUTION =
          (V2_QUERYCONTRACT_NONEXECUTION + ["MERCHANT PERMISSION ERROR", "MERCHANT AUTHORITY ERROR"]).freeze
        V2_CONTRACTORDER_NONEXECUTION =
          (V2_DELETECONTRACT_NONEXECUTION + ["INVALID PLAN_ID", "CONTRACT_CODE DUPLICATION"]).freeze

        def cancel_subscription(subscription:)
          return { status: :cancelled } if subscription.psp_agreement_id.blank?

          v2_post("/papay/deletecontract", {
            "contract_id" => subscription.psp_agreement_id,
            "contract_termination_remark" => "merchant_cancelled",
            "version" => "1.0"
          }, nonce: false, nonexecution_codes: V2_DELETECONTRACT_NONEXECUTION)
          { status: :cancelled }
        end

        def charge_subscription(subscription:, payment:)
          params = {
            "body" => v2_truncate(subscription.plan_name, 127),
            "out_trade_no" => payment.out_trade_no,
            "total_fee" => fen(payment.amount),
            "fee_type" => "CNY",
            "notify_url" => notify_url,
            "trade_type" => "PAP",
            "contract_id" => subscription.psp_agreement_id
          }
          ip = payment.attempt_context["client_ip"].presence
          params["spbill_create_ip"] = ip if ip
          { status: :pending, raw: v2_post("/pay/pappayapply", params, nonexecution_codes: V2_PAPAYAPPLY_NONEXECUTION) }
        end

        def sign_with_payment(order:, payment:, subscription:, flow:, openid: nil, client_ip: nil)
          trade_type = V2_TRADE_TYPES.fetch(flow.to_sym) { raise ArgumentError, "unsupported WeChat Pay flow: #{flow.inspect}" }
          params = {
            "contract_mchid" => account.merchant_id,
            "contract_appid" => v2_appid,
            "out_trade_no" => payment.out_trade_no,
            "body" => v2_truncate(order.subject.presence || subscription.plan_name, 127),
            "notify_url" => notify_url,
            "total_fee" => fen(order.amount),
            "spbill_create_ip" => client_ip.to_s.presence || "127.0.0.1",
            "trade_type" => trade_type,
            "plan_id" => account.credential(:papay_plan_id).to_s,
            "contract_code" => subscription.agreement_code,
            "request_serial" => v2_request_serial(payment),
            "contract_display_account" => v2_display_account(subscription.plan_name),
            "contract_notify_url" => notify_url
          }
          params["product_id"] = payment.out_trade_no if trade_type == "NATIVE"
          params["openid"] = openid if trade_type == "JSAPI" && openid.present?
          hash = v2_post("/pay/contractorder", params, nonexecution_codes: V2_CONTRACTORDER_NONEXECUTION)
          unless hash["contract_result_code"].blank? || hash["contract_result_code"] == "SUCCESS"
            raise Payments::Errors::ApiError.new(
              hash["contract_err_code_des"].presence || hash["contract_err_code"].presence || "contract_result_code FAIL",
              code: hash["contract_err_code"], payload: hash, definitive: V2_CONTRACTORDER_NONEXECUTION.include?(hash["contract_err_code"].to_s)
            )
          end

          prepay =
            case trade_type
            when "NATIVE" then { code_url: hash["code_url"] }
            when "MWEB" then { h5_url: hash["mweb_url"] }
            else v2_jsapi_params(hash["prepay_id"])
            end
          { prepay_payload: prepay }
        end

        def query_agreement(subscription:)
          hash = v2_post("/papay/querycontract", {
            "plan_id" => account.credential(:papay_plan_id).to_s,
            "contract_code" => subscription.agreement_code,
            "version" => "1.0"
          }, nonce: false, nonexecution_codes: V2_QUERYCONTRACT_NONEXECUTION)
          {
            state: v2_contract_state(hash),
            contract_id: hash["contract_id"],
            openid: hash["openid"],
            plan_id: hash["plan_id"],
            contract_code: hash["contract_code"],
            raw: hash
          }
        end

        private

        def v2_order?(payment)
          V2_ORDER_OPERATIONS.include?(payment.attempt_context["operation"])
        end

        def v2_appid
          account.credential(:appid).to_s
        end

        def v2_api_key
          key = account.credential(:api_key_v2).to_s
          raise Payments::Errors::CredentialsMissing, "APIv2 key not configured" if key.blank?

          key
        end

        def v2_truncate(value, limit)
          value.to_s[0, limit]
        end

        def v2_display_account(value)
          v2_truncate(value.to_s.encode("UTF-8").chars.reject { |char| char.bytesize > 3 }.join, 64)
        end

        def v2_request_serial(payment)
          serial = payment.attempt_context["request_serial"].to_s.sub(/\A0+/, "")
          serial = payment.id.to_s if serial.blank?
          serial
        end

        # Every APIv2 call identifies the merchant by appid + mch_id.
        def v2_post(path, params, nonce: true, nonexecution_codes: [])
          payload = { "appid" => v2_appid, "mch_id" => account.merchant_id }.merge(params.stringify_keys)
          payload["nonce_str"] = SecureRandom.hex(16) if nonce && payload["nonce_str"].blank?
          payload["sign"] = ProtocolV2.sign(payload, v2_api_key)
          response = http_post(
            HOST + path,
            body: ProtocolV2.to_xml(payload),
            headers: { "Content-Type" => "text/xml" }
          )
          hash = ProtocolV2.parse(response.body, error: Payments::Errors::TransportError)
          if hash["return_code"] != "SUCCESS"
            raise Payments::Errors::ApiError.new(
              hash["return_msg"].presence || "WeChat V2 return_code FAIL",
              code: hash["return_code"], payload: hash, definitive: true
            )
          end
          verify_v2_response_sign!(hash)
          if hash["result_code"] == "FAIL"
            err = hash["err_code"].to_s
            if err == "SYSTEMERROR"
              raise Payments::Errors::TransportError, hash["err_code_des"].presence || err
            end

            raise Payments::Errors::ApiError.new(
              hash["err_code_des"].presence || err.presence || "WeChat V2 result_code FAIL",
              code: err, payload: hash, definitive: nonexecution_codes.include?(err)
            )
          end
          hash
        end

        def verify_v2_response_sign!(hash)
          return if ProtocolV2.signed?(hash, v2_api_key)

          raise Payments::Errors::TransportError, "WeChat V2 response signature mismatch"
        end

        def v2_jsapi_params(prepay_id)
          appid = v2_appid
          ts = Time.now.to_i.to_s
          nonce = SecureRandom.hex(16)
          package = "prepay_id=#{prepay_id}"
          unsigned = { "appId" => appid, "timeStamp" => ts, "nonceStr" => nonce, "package" => package, "signType" => "MD5" }
          unsigned.merge("paySign" => ProtocolV2.sign(unsigned, v2_api_key)).symbolize_keys
        end

        def v2_query(payment)
          hash = v2_post("/pay/orderquery", { "out_trade_no" => payment.out_trade_no },
                         nonexecution_codes: V2_QUERY_NONEXECUTION)
          currency = reported_currency(hash["fee_type"].presence || "CNY")
          {
            status: V2_TRADE_STATES.fetch(hash["trade_state"], :failed),
            psp_transaction_id: hash["transaction_id"],
            raw: hash,
            currency: currency,
            amount: reported_amount(hash["total_fee"], currency: currency, minor_units: true),
            settled_at: v2_settled_at(hash["time_end"])
          }
        end

        def v2_close(payment)
          v2_post("/pay/closeorder", { "out_trade_no" => payment.out_trade_no }, nonexecution_codes: V2_CLOSE_NONEXECUTION)
          { status: :closed }
        rescue Payments::Errors::ApiError => e
          return { status: :closed } if e.code == "ORDERCLOSED"
          raise
        end

        def v2_contract_state(hash)
          case hash["contract_state"].to_s
          when "0" then :signed
          when "1"
            if hash["contract_terminated_time"].present? || hash["contract_termination_mode"].present?
              :terminated
            else
              :unsigned
            end
          else
            :unsigned
          end
        end

        def v2_settled_at(value)
          return nil if value.blank?

          zone = Time.find_zone(V2_TIMEZONE)
          if value.to_s.match?(/\A\d{14}\z/)
            zone.strptime(value.to_s, "%Y%m%d%H%M%S")
          else
            reported_time(value, zone: zone)
          end
        rescue ArgumentError, TypeError
          raise Payments::Errors::TransportError, "invalid PSP settlement timestamp"
        end

        def v2_notified_time(value)
          notified_time(value, zone: Time.find_zone(V2_TIMEZONE))
        end

        def v2_capture_payload?(payload)
          payload["return_code"].present? || payload["total_fee"].present? ||
            payload["cash_fee"].present? || payload["time_end"].present?
        end

        def v2_reported_capture(payload)
          total = payload["total_fee"].presence || payload["cash_fee"]
          currency = reported_currency(payload["fee_type"].presence || "CNY")
          {
            amount: reported_amount(total, currency: currency, minor_units: true),
            currency: currency,
            settled_at: v2_settled_at(payload["time_end"]),
            amount_required: true
          }
        end

        def verify_v2_notification(body)
          hash = ProtocolV2.parse(body, error: Payments::Errors::SignatureInvalid)
          unless hash["return_code"] == "SUCCESS"
            raise Payments::Errors::SignatureInvalid, "WeChat V2 notification return_code is not SUCCESS"
          end
          unless ProtocolV2.signed?(hash, v2_api_key)
            raise Payments::Errors::SignatureInvalid, "invalid WeChat V2 notification signature"
          end
          if hash["mch_id"].present? && hash["mch_id"] != account.merchant_id.to_s
            raise Payments::Errors::SignatureInvalid, "notification mch_id does not match account"
          end
          if hash["appid"].present? && hash["appid"] != v2_appid
            raise Payments::Errors::SignatureInvalid, "notification appid does not match account"
          end
          plan_id = account.credential(:papay_plan_id).to_s
          if hash["plan_id"].present? && hash["plan_id"] != plan_id
            raise Payments::Errors::SignatureInvalid, "notification plan_id does not match account"
          end
          hash
        end

        def parse_v2_webhook(payload)
          events = []
          change_type = payload["change_type"].to_s
          if change_type == "ADD" || change_type == "DELETE"
            events << {
              kind: :agreement,
              agreement_code: payload["contract_code"],
              psp_agreement_id: payload["contract_id"],
              state: change_type == "ADD" ? :signed : :terminated,
              payer_ref: payload["openid"],
              plan_ref: payload["plan_id"],
              at: v2_notified_time(payload["operate_time"]),
              raw: payload
            }
          end
          event = v2_payment_event(payload)
          events << event if event
          events
        end

        def v2_payment_event(payload)
          out_trade_no = payload["out_trade_no"]
          return if out_trade_no.blank?

          result_code = payload["result_code"].to_s
          err_code = payload["err_code"].to_s
          if result_code == "SUCCESS"
            currency = payload["fee_type"].presence || "CNY"
            total = payload["total_fee"]
            {
              kind: :payment, out_trade_no: out_trade_no, state: :succeeded,
              psp_transaction_id: payload["transaction_id"],
              amount: Payments::Money.from_smallest_unit(total, currency)&.amount,
              currency: currency,
              amount_required: true,
              settled_at: v2_notified_time(payload["time_end"]),
              notify: payload
            }
          elsif result_code == "FAIL" && err_code == "SYSTEMERROR"
            { kind: :payment, out_trade_no: out_trade_no, state: :retry, reason: "SYSTEMERROR",
              psp_transaction_id: payload["transaction_id"], amount: nil, currency: nil,
              settled_at: nil, notify: payload }
          elsif result_code == "FAIL"
            { kind: :payment, out_trade_no: out_trade_no, state: :failed, reason: err_code.presence || "FAIL",
              psp_transaction_id: payload["transaction_id"], amount: nil, currency: nil,
              settled_at: nil, notify: payload }
          end
        end
      end
    end
  end
end
