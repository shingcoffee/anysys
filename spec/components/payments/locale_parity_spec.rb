# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Payments recurring locale key parity" do
  def flatten_keys(value, prefix = nil)
    return { prefix => value.to_s.scan(/%\{([^}]+)\}/).flatten.sort } unless value.is_a?(Hash)

    value.each_with_object({}) do |(key, item), acc|
      acc.merge!(flatten_keys(item, [prefix, key].compact.join(".")))
    end
  end

  def load_tree(file, *path)
    YAML.load_file(Rails.root.join("config/locales/#{file}")).dig(*path)
  end

  it "keeps new comp_payments subscription blocks in en/zh-CN parity" do
    blocks = [
      ["comp_payments.en.yml", "en", "activemodel", "errors", "models", "payments/contracts/subscription"],
      ["comp_payments.zh-CN.yml", "zh-CN", "activemodel", "errors", "models", "payments/contracts/subscription"]
    ].map { |file, *path| flatten_keys(load_tree(file, *path)) }
    expect(blocks[0]).to eq(blocks[1])

    admin = %w[en zh-CN].map do |locale|
      flatten_keys(load_tree("comp_payments.#{locale}.yml", locale, "comp_payments", "admin", "subscriptions"))
    end
    expect(admin[0]).to eq(admin[1])

    wallet = %w[en zh-CN].map do |locale|
      flatten_keys(load_tree("comp_payments.#{locale}.yml", locale, "comp_payments", "member", "wallet"))
    end
    expect(wallet[0]).to eq(wallet[1])

    %w[wallet_unavailable wallet_setup_failed wallet_setup_limit wallet_approve_invalid wallet_tenant_mismatch].each do |key|
      en = load_tree("comp_payments.en.yml", "en", "comp_payments", "flash", key)
      zh = load_tree("comp_payments.zh-CN.yml", "zh-CN", "comp_payments", "flash", key)
      expect(en.scan(/%\{([^}]+)\}/).flatten.sort).to eq(zh.scan(/%\{([^}]+)\}/).flatten.sort)
    end
  end

  it "keeps new settings_billing renewal and pay-and-sign keys in parity" do
    %w[authorize_renewal authorize_renewal_help].each do |key|
      en = load_tree("settings_billing.en.yml", "en", "settings_billing", "one_time_payment", key)
      zh = load_tree("settings_billing.zh-CN.yml", "zh-CN", "settings_billing", "one_time_payment", key)
      expect(en.scan(/%\{([^}]+)\}/).flatten.sort).to eq(zh.scan(/%\{([^}]+)\}/).flatten.sort)
    end

    en = load_tree("settings_billing.en.yml", "en", "settings_billing", "payment_methods", "pay_and_sign_note")
    zh = load_tree("settings_billing.zh-CN.yml", "zh-CN", "settings_billing", "payment_methods", "pay_and_sign_note")
    expect(en.scan(/%\{([^}]+)\}/).flatten.sort).to eq(zh.scan(/%\{([^}]+)\}/).flatten.sort)
  end
end
