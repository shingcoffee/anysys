# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Providers do
  it "does not release an attempt for an unclassified API error even if its payload resembles not-found" do
    error = Payments::Errors::ApiError.new("unclassified query response", code: "40004",
      payload: { "sub_code" => "ACQ.TRADE_NOT_EXIST" }, definitive: false)
    expect(described_class.not_found?(error, "alipay")).to be(false)
  end

  it "recognizes an authoritative vendor not-found rejection" do
    error = Payments::Errors::ApiError.new("trade does not exist", code: "40004",
      payload: { "sub_code" => "ACQ.TRADE_NOT_EXIST" }, definitive: true)
    expect(described_class.not_found?(error, "alipay")).to be(true)
  end

  it "reads WeChat err_code and PayPal error name for not-found and failure_code" do
    wechat = Payments::Errors::ApiError.new("order missing", code: "FAIL",
      payload: { "err_code" => "ORDERNOTEXIST" }, definitive: true)
    paypal = Payments::Errors::ApiError.new("HTTP 404", code: 404,
      payload: { "name" => "RESOURCE_NOT_FOUND" }, definitive: true)
    expect(described_class.not_found?(wechat, "wechat_pay")).to be(true)
    expect(described_class.not_found?(paypal, "paypal")).to be(true)
    expect(described_class.failure_code(wechat)).to eq("ORDERNOTEXIST")
    expect(described_class.failure_code(paypal)).to eq("RESOURCE_NOT_FOUND")
  end

  it "treats a PayPal HTTP 404 as not-found even without a RESOURCE_NOT_FOUND name" do
    error = Payments::Errors::ApiError.new("HTTP 404", code: 404, payload: {}, definitive: true)
    expect(described_class.not_found?(error, "paypal")).to be(true)
    expect(described_class.not_found?(error, "stripe")).to be(false)
  end
end
