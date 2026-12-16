# frozen_string_literal: true

# Shared builders for PayPal/WeChat recurring request specs. HTTP is stubbed
# at the PSP boundary; Payments::Gateway is not.
module PaymentsRecurringHelpers
  WECHAT_HOST = Payments::Gateways::WechatPay::HOST
  PAYPAL_SANDBOX = "https://api-m.sandbox.paypal.com"
  API_KEY_V2 = "192006250b4c09247ec02edce69f6a2d"
  PRIVATE_PEM = File.read(Rails.root.join("spec/fixtures/payments/keys/test_rsa_private.pem"))
  PUBLIC_PEM = File.read(Rails.root.join("spec/fixtures/payments/keys/test_rsa_public.pem"))

  def paypal_sandbox = PAYPAL_SANDBOX
  def wechat_host = WECHAT_HOST
  def api_key_v2 = API_KEY_V2

  def enable_payment_module!(customer)
    enable_module!("authentication", customer, name: "Authentication")
    enable_module!("payment", customer, name: "Payments")
  end

  def enable_wechat_recurring!(customer, merchant_id:, plan_id: "123", appid: "wxappid123", api_key_v2: API_KEY_V2)
    Payments::PlatformGateway.for_provider("wechat_pay").update!(available: true)
    account = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: customer.id, provider: "wechat_pay", mode: "sandbox") ||
      create(:payment_merchant_account, :wechat_pay, customer: customer, merchant_id: merchant_id)
    account.update!(merchant_id: merchant_id) if account.merchant_id != merchant_id
    account.write_credentials(
      appid: appid, api_key_v3: "k", private_key_pem: PRIVATE_PEM,
      platform_public_key_pem: PUBLIC_PEM, wechat_cert_serial: "S1",
      api_key_v2: api_key_v2, papay_plan_id: plan_id
    )
    account.save!
    account
  end

  def enable_paypal_recurring!(customer, merchant_id:, webhook_id: "wh_recurring")
    Payments::PlatformGateway.for_provider("paypal").update!(available: true)
    account = Payments::MerchantAccount.unscoped_by_tenant.find_by(customer_id: customer.id, provider: "paypal", mode: "sandbox") ||
      create(:payment_merchant_account, :paypal, customer: customer, merchant_id: merchant_id)
    account.update!(merchant_id: merchant_id) if account.merchant_id != merchant_id
    account.write_credentials(client_id: "paypal_client", client_secret: "paypal_secret", webhook_id: webhook_id)
    account.save!
    account
  end

  def signed_wechat_xml(params, key = API_KEY_V2)
    hash = params.stringify_keys
    hash["sign"] = Payments::Gateways::WechatPay::ProtocolV2.sign(hash, key)
    Payments::Gateways::WechatPay::ProtocolV2.to_xml(hash)
  end

  def stub_wechat_v2(path, response_params, key: API_KEY_V2, &block)
    stub_request(:post, "#{WECHAT_HOST}#{path}")
      .with { |req| block ? block.call(req) : true }
      .to_return(status: 200, body: signed_wechat_xml(response_params, key), headers: { "Content-Type" => "text/xml" })
  end

  def wechat_v2_success(extra = {})
    { "return_code" => "SUCCESS", "return_msg" => "OK", "result_code" => "SUCCESS", "nonce_str" => "resp-nonce" }.merge(extra)
  end

  def post_wechat_notice(params, key: API_KEY_V2)
    xml = signed_wechat_xml(params, key)
    post "/payments/webhooks/wechat_pay", params: xml, headers: { "Content-Type" => "application/xml" }
    xml
  end

  def expect_wechat_success_ack
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/xml")
    expect(response.body).to include("SUCCESS")
    expect(response.body).to include("<xml>")
  end

  def stub_paypal_oauth
    stub_request(:post, "#{PAYPAL_SANDBOX}/v1/oauth2/token")
      .to_return(status: 200, body: { access_token: "test_bearer_token", expires_in: 32_400 }.to_json,
                 headers: { "Content-Type" => "application/json" })
  end

  def paypal_webhook_headers
    {
      "Paypal-Transmission-Id" => "trans-id-recurring",
      "Paypal-Transmission-Time" => "2026-12-16T12:00:00Z",
      "Paypal-Cert-Url" => "https://api.paypal.com/cert",
      "Paypal-Auth-Algo" => "SHA256withRSA",
      "Paypal-Transmission-Sig" => "sig-recurring",
      "Content-Type" => "application/json"
    }
  end

  def stub_paypal_verify(status: "SUCCESS")
    stub_request(:post, "#{PAYPAL_SANDBOX}/v1/notifications/verify-webhook-signature")
      .to_return(status: 200, body: { verification_status: status }.to_json,
                 headers: { "Content-Type" => "application/json" })
  end

  def post_paypal_webhook(payload)
    post "/payments/webhooks/paypal", params: payload.to_json, headers: paypal_webhook_headers
  end

  def completed_paypal_order(capture_id:, amount:, currency: "USD")
    {
      id: "ORDER-MIT",
      status: "COMPLETED",
      purchase_units: [{
        payments: {
          captures: [{
            id: capture_id,
            status: "COMPLETED",
            amount: { value: amount, currency_code: currency },
            create_time: "2026-12-16T12:00:00Z"
          }]
        }
      }]
    }
  end
end
