# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Gateways::WechatPay, "periodic deduction (APIv2 papay)" do
  let_it_be(:customer) { create(:customer) }
  let(:private_pem) { File.read("spec/fixtures/payments/keys/test_rsa_private.pem") }
  let(:public_pem)  { File.read("spec/fixtures/payments/keys/test_rsa_public.pem") }
  let(:api_key_v2) { "192006250b4c09247ec02edce69f6a2d" }
  let(:account) do
    create(:payment_merchant_account,
           provider: "wechat_pay", mode: "sandbox", merchant_id: "wx_m1", status: "active",
           credentials: {
             appid: "wxappid123", api_key_v3: "apikey", private_key_pem: private_pem,
             platform_public_key_pem: public_pem, wechat_cert_serial: "SER1",
             api_key_v2: api_key_v2, papay_plan_id: "123"
           })
  end
  let(:gateway) { described_class.new(account: account) }
  let(:order) { create(:payment_order, external_ref: "e1", amount: 1.00, subject: "Gold plan") }
  let(:subscription) do
    create(:payment_subscription, customer: customer, provider: "wechat_pay", currency: "cny",
           plan_name: "Gold", agreement_code: "acABC123",
           psp_agreement_id: "Wx15463511252015071056489715")
  end
  let(:notify_url) { "https://example.com/payments/webhooks/wechat_pay" }

  before do
    Current.customer = customer
    allow_any_instance_of(described_class).to receive(:notify_url).and_return(notify_url)
    allow(SecureRandom).to receive(:hex).with(16).and_return("n" * 32)
  end

  def v2_payment(operation:, flow: "qr", extras: {})
    create(:payment, payment_order: order, provider: "wechat_pay", flow: flow,
           out_trade_no: "ot-v2-1", amount: 1.00).tap do |payment|
      payment.update!(prepay_payload: {
        Payments::Payment::ATTEMPT_CONTEXT_KEY => {
          "operation" => operation, "request_serial" => "1695"
        }.merge(extras)
      })
    end
  end

  def signed_xml(params, key = api_key_v2)
    hash = params.stringify_keys
    hash["sign"] = Payments::Gateways::WechatPay::ProtocolV2.sign(hash, key)
    Payments::Gateways::WechatPay::ProtocolV2.to_xml(hash)
  end

  def stub_v2(path, response_params, status: 200)
    captured = nil
    stub_request(:post, "#{described_class::HOST}#{path}")
      .with { |req| captured = req; true }
      .to_return(status: status, body: signed_xml(response_params), headers: { "Content-Type" => "text/xml" })
    captured
  end

  def request_hash(captured)
    Payments::Gateways::WechatPay::ProtocolV2.parse(captured.body)
  end

  describe ".recurring_ready? and #configured?" do
    it "is ready only with an APIv2 key and numeric plan id" do
      expect(described_class.recurring_ready?(account)).to be(true)
      expect(described_class.recurring_ready?(nil)).to be(false)
      account.write_credentials(papay_plan_id: "abc")
      expect(described_class.recurring_ready?(account)).to be(false)
    end

    it "authorizes member recurring via pay-and-sign on the monthly template" do
      expect(described_class.member_recurring_flow).to eq(:pay_and_sign)
      expect(described_class.recurring_cycles).to eq(%w[monthly])
      expect(described_class.live_agreements_per_member).to eq(1)
      expect(described_class.redirect_url_allowed?("https://paypal.com/agreements/approve")).to be(false)
    end

    it "keeps configured? true without the optional V2 fields" do
      bare = create(:payment_merchant_account,
                    provider: "wechat_pay", mode: "production", merchant_id: "wx_bare", status: "active",
                    credentials: {
                      appid: "wxappid123", api_key_v3: "apikey", private_key_pem: private_pem,
                      platform_public_key_pem: public_pem, wechat_cert_serial: "SER1"
                    })
      expect(bare.configured?).to be(true)
      expect(described_class.recurring_ready?(bare)).to be(false)
    end
  end

  describe "#sign_with_payment" do
    let(:success_fields) do
      {
        "return_code" => "SUCCESS", "return_msg" => "OK", "result_code" => "SUCCESS",
        "contract_result_code" => "SUCCESS", "appid" => "wxappid123", "mch_id" => "wx_m1",
        "nonce_str" => "resp-nonce", "prepay_id" => "wx201410272009395522657a690389285100",
        "trade_type" => "NATIVE", "code_url" => "weixin://wxpay/s/An4baqw", "out_trade_no" => "ot-v2-1"
      }
    end

    it "posts pay/contractorder NATIVE fields and returns code_url" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/contractorder")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(success_fields), headers: { "Content-Type" => "text/xml" })
      payment = v2_payment(operation: "sign_with_payment")
      result = gateway.sign_with_payment(order: order, payment: payment, subscription: subscription,
                                         flow: :qr, client_ip: "123.12.12.123")
      hash = request_hash(captured)
      expect(hash).to include(
        "appid" => "wxappid123", "mch_id" => "wx_m1", "contract_mchid" => "wx_m1",
        "contract_appid" => "wxappid123", "out_trade_no" => "ot-v2-1", "nonce_str" => "n" * 32,
        "body" => "Gold plan", "notify_url" => notify_url, "total_fee" => "100",
        "spbill_create_ip" => "123.12.12.123", "trade_type" => "NATIVE", "product_id" => "ot-v2-1",
        "plan_id" => "123", "contract_code" => "acABC123", "request_serial" => "1695",
        "contract_display_account" => "Gold", "contract_notify_url" => notify_url
      )
      expect(hash).not_to have_key("openid")
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(hash, api_key_v2)).to be(true)
      expect(captured.headers["Content-Type"]).to eq("text/xml")
      expect(result[:prepay_payload]).to eq(code_url: "weixin://wxpay/s/An4baqw")
    end

    it "posts MWEB and maps mweb_url onto h5_url" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/contractorder")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(success_fields.merge(
          "trade_type" => "MWEB", "mweb_url" => "https://wx.tenpay.com/cgi-bin/mmpayweb-bin/checkmweb?prepay_id=p"
        )), headers: { "Content-Type" => "text/xml" })
      payment = v2_payment(operation: "sign_with_payment", flow: "h5")
      result = gateway.sign_with_payment(order: order, payment: payment, subscription: subscription, flow: :h5)
      expect(request_hash(captured)["trade_type"]).to eq("MWEB")
      expect(request_hash(captured)).not_to have_key("product_id")
      expect(result[:prepay_payload]).to eq(h5_url: "https://wx.tenpay.com/cgi-bin/mmpayweb-bin/checkmweb?prepay_id=p")
    end

    it "posts JSAPI with openid and recomputes paySign with the APIv2 key" do
      travel_to Time.zone.at(1_414_561_699) do
        captured = nil
        stub_request(:post, "#{described_class::HOST}/pay/contractorder")
          .with { |req| captured = req; true }
          .to_return(status: 200, body: signed_xml(success_fields.merge(
            "trade_type" => "JSAPI", "prepay_id" => "u802345jgfjsdfgsdg888"
          )), headers: { "Content-Type" => "text/xml" })
        payment = v2_payment(operation: "sign_with_payment", flow: "jsapi")
        result = gateway.sign_with_payment(order: order, payment: payment, subscription: subscription,
                                           flow: :jsapi, openid: "oUpF8uMuAJO_M2pxb1Q9zNjWeS6o")
        posted = request_hash(captured)
        expect(posted["trade_type"]).to eq("JSAPI")
        expect(posted["openid"]).to eq("oUpF8uMuAJO_M2pxb1Q9zNjWeS6o")
        expect(posted).not_to have_key("product_id")
        prepay = result[:prepay_payload]
        expect(prepay[:appId]).to eq("wxappid123")
        expect(prepay[:timeStamp]).to eq("1414561699")
        expect(prepay[:nonceStr]).to eq("n" * 32)
        expect(prepay[:package]).to eq("prepay_id=u802345jgfjsdfgsdg888")
        expect(prepay[:signType]).to eq("MD5")
        expected_sign = Payments::Gateways::WechatPay::ProtocolV2.sign(
          { "appId" => "wxappid123", "timeStamp" => "1414561699", "nonceStr" => "n" * 32,
            "package" => "prepay_id=u802345jgfjsdfgsdg888", "signType" => "MD5" },
          api_key_v2
        )
        expect(prepay[:paySign]).to eq(expected_sign)
      end
    end

    it "raises ApiError when contract_result_code is FAIL" do
      stub_request(:post, "#{described_class::HOST}/pay/contractorder")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS",
          "contract_result_code" => "FAIL", "contract_err_code" => "CONTRACT_CODE DUPLICATION",
          "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      payment = v2_payment(operation: "sign_with_payment")
      expect {
        gateway.sign_with_payment(order: order, payment: payment, subscription: subscription, flow: :qr)
      }.to raise_error(Payments::Errors::ApiError) { |error|
        expect(error.code).to eq("CONTRACT_CODE DUPLICATION")
        expect(error.definitive?).to be(true)
      }
    end
  end

  describe "#charge_subscription" do
    it "posts pay/pappayapply PAP fields and returns pending" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/pappayapply")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "return_msg" => "OK", "result_code" => "SUCCESS",
          "appid" => "wxappid123", "mch_id" => "wx_m1", "nonce_str" => "resp"
        ), headers: { "Content-Type" => "text/xml" })
      payment = v2_payment(operation: "charge_subscription", extras: { "client_ip" => "8.8.8.8" })
      result = gateway.charge_subscription(subscription: subscription, payment: payment)
      hash = request_hash(captured)
      expect(hash).to include(
        "appid" => "wxappid123", "mch_id" => "wx_m1", "nonce_str" => "n" * 32, "body" => "Gold",
        "out_trade_no" => "ot-v2-1", "total_fee" => "100", "fee_type" => "CNY",
        "spbill_create_ip" => "8.8.8.8", "notify_url" => notify_url, "trade_type" => "PAP",
        "contract_id" => "Wx15463511252015071056489715"
      )
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(hash, api_key_v2)).to be(true)
      expect(result[:status]).to eq(:pending)
      expect(result[:raw]["result_code"]).to eq("SUCCESS")
    end

    it "omits spbill_create_ip when the client IP is blank" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/pappayapply")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "nonce_str" => "resp"
        ), headers: { "Content-Type" => "text/xml" })
      payment = v2_payment(operation: "charge_subscription")
      gateway.charge_subscription(subscription: subscription, payment: payment)
      expect(request_hash(captured)).not_to have_key("spbill_create_ip")
    end
  end

  describe "error mapping" do
    it "raises a definitive ApiError when return_code is FAIL" do
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .to_return(status: 200, body: Payments::Gateways::WechatPay::ProtocolV2.to_xml(
          "return_code" => "FAIL", "return_msg" => "签名失败"
        ), headers: { "Content-Type" => "text/xml" })
      expect {
        gateway.query(payment: v2_payment(operation: "charge_subscription"))
      }.to raise_error(Payments::Errors::ApiError) { |error|
        expect(error.definitive?).to be(true)
        expect(error.message).to include("签名失败")
      }
    end

    it "raises TransportError when result_code FAIL is SYSTEMERROR" do
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "SYSTEMERROR",
          "err_code_des" => "系统错误", "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect {
        gateway.query(payment: v2_payment(operation: "charge_subscription"))
      }.to raise_error(Payments::Errors::TransportError, /系统错误/)
    end

    it "raises a definitive ApiError for ORDERNOTEXIST" do
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "ORDERNOTEXIST",
          "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect {
        gateway.query(payment: v2_payment(operation: "charge_subscription"))
      }.to raise_error(Payments::Errors::ApiError) { |error|
        expect(error.code).to eq("ORDERNOTEXIST")
        expect(error.definitive?).to be(true)
      }
    end

    it "raises TransportError when the response sign is wrong" do
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .to_return(status: 200, body: Payments::Gateways::WechatPay::ProtocolV2.to_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "sign" => "0" * 32, "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect {
        gateway.query(payment: v2_payment(operation: "charge_subscription"))
      }.to raise_error(Payments::Errors::TransportError, /signature/)
    end
  end

  describe "#query" do
    def stub_query(trade_state, extra = {})
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .to_return(status: 200, body: signed_xml({
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "trade_state" => trade_state,
          "transaction_id" => "TX-V2", "total_fee" => "100", "fee_type" => "CNY",
          "time_end" => "20141030133525", "nonce_str" => "n"
        }.merge(extra)), headers: { "Content-Type" => "text/xml" })
    end

    it "posts orderquery by out_trade_no and maps SUCCESS" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/orderquery")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "trade_state" => "SUCCESS",
          "transaction_id" => "TX-V2", "total_fee" => "100", "fee_type" => "CNY",
          "time_end" => "20141030133525", "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      res = gateway.query(payment: v2_payment(operation: "charge_subscription"))
      posted = request_hash(captured)
      expect(posted).to include("appid" => "wxappid123", "mch_id" => "wx_m1", "out_trade_no" => "ot-v2-1",
                                "nonce_str" => "n" * 32)
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)
      expect(res).to include(status: :succeeded, psp_transaction_id: "TX-V2",
                             amount: BigDecimal("1.00"), currency: "CNY")
      expect(res[:settled_at]).to eq(Time.find_zone("Asia/Shanghai").strptime("20141030133525", "%Y%m%d%H%M%S"))
    end

    it "maps REFUND to :succeeded" do
      stub_query("REFUND")
      expect(gateway.query(payment: v2_payment(operation: "sign_with_payment"))[:status]).to eq(:succeeded)
    end

    %w[ACCEPT NOTPAY USERPAYING].each do |state|
      it "maps #{state} to :pending" do
        stub_query(state)
        expect(gateway.query(payment: v2_payment(operation: "charge_subscription"))[:status]).to eq(:pending)
      end
    end

    %w[CLOSED REVOKED].each do |state|
      it "maps #{state} to :closed" do
        stub_query(state)
        expect(gateway.query(payment: v2_payment(operation: "charge_subscription"))[:status]).to eq(:closed)
      end
    end

    it "maps PAYERROR to :failed" do
      stub_query("PAYERROR")
      expect(gateway.query(payment: v2_payment(operation: "charge_subscription"))[:status]).to eq(:failed)
    end

    it "uses APIv3 query for non-v2 payments" do
      stub_request(:get, %r{/v3/pay/transactions/out-trade-no/ot-1})
        .to_return(status: 200, body: '{"trade_state":"SUCCESS","transaction_id":"TX123"}',
                   headers: { "Content-Type" => "application/json" })
      payment = create(:payment, payment_order: order, provider: "wechat_pay", flow: "qr",
                       out_trade_no: "ot-1", amount: 1.00)
      expect(gateway.query(payment: payment)[:status]).to eq(:succeeded)
      expect(a_request(:post, "#{described_class::HOST}/pay/orderquery")).not_to have_been_made
    end
  end

  describe "#close" do
    it "posts pay/closeorder for v2 payments" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/pay/closeorder")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect(gateway.close(payment: v2_payment(operation: "charge_subscription"))).to eq(status: :closed)
      posted = request_hash(captured)
      expect(posted).to include("appid" => "wxappid123", "mch_id" => "wx_m1", "out_trade_no" => "ot-v2-1")
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)
    end

    it "treats ORDERCLOSED as closed success" do
      stub_request(:post, "#{described_class::HOST}/pay/closeorder")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "ORDERCLOSED", "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect(gateway.close(payment: v2_payment(operation: "sign_with_payment"))).to eq(status: :closed)
    end

    it "raises a non-definitive ApiError for ORDERPAID" do
      stub_request(:post, "#{described_class::HOST}/pay/closeorder")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "ORDERPAID", "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect {
        gateway.close(payment: v2_payment(operation: "charge_subscription"))
      }.to raise_error(Payments::Errors::ApiError) { |error|
        expect(error.code).to eq("ORDERPAID")
        expect(error.definitive?).to be(false)
      }
    end

    it "uses APIv3 close for non-v2 payments" do
      stub_request(:post, %r{/v3/pay/transactions/out-trade-no/.+/close})
        .to_return(status: 204, body: "")
      payment = create(:payment, payment_order: order, provider: "wechat_pay", flow: "qr",
                       out_trade_no: "ot-1", amount: 1.00)
      expect(gateway.close(payment: payment)).to eq(status: :closed)
      expect(a_request(:post, "#{described_class::HOST}/pay/closeorder")).not_to have_been_made
    end
  end

  describe "#cancel_subscription" do
    it "posts papay/deletecontract with contract_id and version 1.0" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/papay/deletecontract")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "contract_id" => subscription.psp_agreement_id,
          "nonce_str" => "n"
        ), headers: { "Content-Type" => "text/xml" })
      expect(gateway.cancel_subscription(subscription: subscription)).to eq(status: :cancelled)
      posted = request_hash(captured)
      expect(posted).to include(
        "appid" => "wxappid123", "mch_id" => "wx_m1",
        "contract_id" => "Wx15463511252015071056489715",
        "contract_termination_remark" => "merchant_cancelled", "version" => "1.0"
      )
      expect(posted).not_to have_key("nonce_str")
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)
    end
  end

  describe "#query_agreement" do
    it "posts papay/querycontract with plan_id and contract_code" do
      captured = nil
      stub_request(:post, "#{described_class::HOST}/papay/querycontract")
        .with { |req| captured = req; true }
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "contract_id" => "Wx15463511252015071056489715",
          "plan_id" => "123", "contract_code" => "acABC123", "contract_state" => "0",
          "openid" => "oHZx6uMbIG46UXQ3SKxVYEgw1LZs"
        ), headers: { "Content-Type" => "text/xml" })
      res = gateway.query_agreement(subscription: subscription)
      posted = request_hash(captured)
      expect(posted).to include(
        "appid" => "wxappid123", "mch_id" => "wx_m1", "plan_id" => "123",
        "contract_code" => "acABC123", "version" => "1.0"
      )
      expect(posted).not_to have_key("nonce_str")
      expect(Payments::Gateways::WechatPay::ProtocolV2.signed?(posted, api_key_v2)).to be(true)
      expect(res).to include(state: :signed, contract_id: "Wx15463511252015071056489715",
                             openid: "oHZx6uMbIG46UXQ3SKxVYEgw1LZs", plan_id: "123",
                             contract_code: "acABC123")
    end

    it "maps contract_state 1 with a termination time to :terminated" do
      stub_request(:post, "#{described_class::HOST}/papay/querycontract")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "contract_state" => "1",
          "contract_terminated_time" => "2015-09-01 10:00:00", "contract_termination_mode" => "3"
        ), headers: { "Content-Type" => "text/xml" })
      expect(gateway.query_agreement(subscription: subscription)[:state]).to eq(:terminated)
    end

    it "maps contract_state 9 to :unsigned" do
      stub_request(:post, "#{described_class::HOST}/papay/querycontract")
        .to_return(status: 200, body: signed_xml(
          "return_code" => "SUCCESS", "result_code" => "SUCCESS", "contract_state" => "9"
        ), headers: { "Content-Type" => "text/xml" })
      expect(gateway.query_agreement(subscription: subscription)[:state]).to eq(:unsigned)
    end
  end

  describe "notifications" do
    def signed_notice(params)
      signed_xml(params.merge("return_code" => "SUCCESS"))
    end

    it "extracts mch_id from V2 XML" do
      body = signed_notice("mch_id" => "wx_m1", "result_code" => "SUCCESS")
      expect(described_class.extract_merchant_id({}, body)).to eq("wx_m1")
    end

    it "acks XML bodies with the documented SUCCESS/OK envelope" do
      expect(described_class.notification_ack("<xml></xml>")).to eq(
        body: "<xml><return_code><![CDATA[SUCCESS]]></return_code><return_msg><![CDATA[OK]]></return_msg></xml>",
        content_type: "application/xml"
      )
      expect(described_class.notification_ack("{}")).to be_nil
    end

    it "verifies a correctly signed XML notification" do
      body = signed_notice("mch_id" => "wx_m1", "appid" => "wxappid123", "plan_id" => "123",
                           "result_code" => "SUCCESS", "out_trade_no" => "ot-v2-1")
      expect(gateway.verify_notification(headers: {}, body: body)).to include("mch_id" => "wx_m1")
    end

    it "rejects a bad XML signature" do
      body = Payments::Gateways::WechatPay::ProtocolV2.to_xml(
        "return_code" => "SUCCESS", "mch_id" => "wx_m1", "sign" => "0" * 32
      )
      expect { gateway.verify_notification(headers: {}, body: body) }
        .to raise_error(Payments::Errors::SignatureInvalid, /signature/)
    end

    it "rejects a notification for another mch_id" do
      body = signed_notice("mch_id" => "other", "appid" => "wxappid123")
      expect { gateway.verify_notification(headers: {}, body: body) }
        .to raise_error(Payments::Errors::SignatureInvalid, /mch_id/)
    end

    it "rejects a notification for another appid" do
      body = signed_notice("mch_id" => "wx_m1", "appid" => "wxOTHER")
      expect { gateway.verify_notification(headers: {}, body: body) }
        .to raise_error(Payments::Errors::SignatureInvalid, /appid/)
    end

    it "rejects a notification for another plan_id" do
      body = signed_notice("mch_id" => "wx_m1", "appid" => "wxappid123", "plan_id" => "999")
      expect { gateway.verify_notification(headers: {}, body: body) }
        .to raise_error(Payments::Errors::SignatureInvalid, /plan_id/)
    end

    it "raises CredentialsMissing when the APIv2 key is absent" do
      allow(account).to receive(:credential).and_call_original
      allow(account).to receive(:credential).with(:api_key_v2).and_return(nil)
      body = signed_notice("mch_id" => "wx_m1")
      expect { gateway.verify_notification(headers: {}, body: body) }
        .to raise_error(Payments::Errors::CredentialsMissing, /APIv2/)
    end

    it "builds V2 event ids" do
      expect(described_class.event_id(
        "return_code" => "SUCCESS", "change_type" => "ADD", "contract_id" => "Wx1", "mch_id" => "wx_m1"
      )).to eq("v2:contract:wx_m1:Wx1:ADD")
      expect(described_class.event_id(
        "return_code" => "SUCCESS", "out_trade_no" => "ot-1", "result_code" => "FAIL",
        "err_code" => "SYSTEMERROR", "mch_id" => "wx_m1"
      )).to eq("v2:pay:wx_m1:ot-1:FAIL:SYSTEMERROR")
    end

    it "parses ADD and DELETE contract notices" do
      add = gateway.parse_webhook(
        "return_code" => "SUCCESS", "result_code" => "SUCCESS", "change_type" => "ADD",
        "contract_code" => "acABC123", "contract_id" => "Wx1", "openid" => "oOPEN",
        "plan_id" => "123", "operate_time" => "2015-07-01 10:00:00"
      )
      expect(add).to contain_exactly(include(
        kind: :agreement, agreement_code: "acABC123", psp_agreement_id: "Wx1",
        state: :signed, payer_ref: "oOPEN", plan_ref: "123"
      ))
      expect(add.first[:at]).to eq(Time.find_zone("Asia/Shanghai").parse("2015-07-01 10:00:00"))

      delete = gateway.parse_webhook(
        "return_code" => "SUCCESS", "change_type" => "DELETE",
        "contract_code" => "acABC123", "contract_id" => "Wx1", "plan_id" => "123",
        "operate_time" => "2015-07-01 10:00:00"
      )
      expect(delete.first[:state]).to eq(:terminated)
    end

    it "parses a deduction SUCCESS notice" do
      events = gateway.parse_webhook(
        "return_code" => "SUCCESS", "result_code" => "SUCCESS", "out_trade_no" => "ot-v2-1",
        "transaction_id" => "1004400740201409030005092168", "total_fee" => "100",
        "time_end" => "20140903131540", "contract_id" => "Wx15463511252015071056489715"
      )
      expect(events).to contain_exactly(include(
        kind: :payment, out_trade_no: "ot-v2-1", state: :succeeded,
        psp_transaction_id: "1004400740201409030005092168", amount: BigDecimal("1.00"),
        currency: "CNY", amount_required: true
      ))
    end

    it "parses FAIL SYSTEMERROR as retry and other FAIL as failed" do
      retry_event = gateway.parse_webhook(
        "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "SYSTEMERROR",
        "out_trade_no" => "ot-v2-1"
      )
      expect(retry_event).to contain_exactly(include(kind: :payment, state: :retry, reason: "SYSTEMERROR"))

      failed = gateway.parse_webhook(
        "return_code" => "SUCCESS", "result_code" => "FAIL", "err_code" => "NOTENOUGH",
        "out_trade_no" => "ot-v2-1"
      )
      expect(failed).to contain_exactly(include(kind: :payment, state: :failed, reason: "NOTENOUGH"))
    end

    it "reads V2 capture assertions from total_fee and time_end" do
      capture = described_class.reported_capture(
        "total_fee" => "100", "fee_type" => "CNY", "time_end" => "20141030133525"
      )
      expect(capture[:amount]).to eq(BigDecimal("1.00"))
      expect(capture[:currency]).to eq("CNY")
      expect(capture[:amount_required]).to be(true)
      expect(capture[:settled_at]).to eq(Time.find_zone("Asia/Shanghai").strptime("20141030133525", "%Y%m%d%H%M%S"))
    end

    it "defaults V2 capture currency to CNY and requires an amount when total_fee is missing" do
      capture = described_class.reported_capture("return_code" => "SUCCESS", "result_code" => "SUCCESS")
      expect(capture[:amount]).to be_nil
      expect(capture[:currency]).to eq("CNY")
      expect(capture[:amount_required]).to be(true)
    end

    it "does not assert a SUCCESS deduction amount when total_fee is missing" do
      events = gateway.parse_webhook(
        "return_code" => "SUCCESS", "result_code" => "SUCCESS", "out_trade_no" => "ot-v2-1"
      )
      expect(events).to contain_exactly(include(
        kind: :payment, state: :succeeded, amount: nil, currency: "CNY", amount_required: true
      ))
    end
  end
end
