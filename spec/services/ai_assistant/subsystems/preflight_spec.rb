# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::Preflight do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }

  def plan(**attrs) = described_class::Plan.new(**attrs)
  def check(build, tenant: customer) = described_class.call(customer: tenant, plan: build)
  def room(item_key, tenant: customer) = Billing::Quota.for(tenant).remaining(item_key)
  def codes(issues) = issues.map(&:code)

  def authentication!(tenant, signup: false, status: :active)
    fm = find_or_create_feature_module!("authentication")
    fm.set_extendable_model!(EntityDefinitions::Capabilities::PERSON_MODEL, true)
    ensure_customer_feature_module(tenant, fm, status: status, configuration: { "allow_registration" => signup }.to_json)
  end

  it "passes a build that fits the plan and the workspace settings" do
    authentication!(customer, signup: true)
    result = check(plan(domains: room("domain"), logins: true, signup: true))

    expect(result.ok).to be(true)
    expect([result.blockers, result.warnings]).to eq([[], []])
  end

  it "blocks a build that needs a new domain when the plan has no domain left" do
    set_free_plan_limits("domain" => 0)
    blocker = check(plan(domains: 1)).blockers.sole

    expect(blocker.code).to eq("domain_quota")
    expect(blocker.message).to eq(I18n.t("ai_assistant.subsystems.preflight.quota_exceeded",
                                         needed: 1, unit: I18n.t("comp_billing.countable_items.domain.unit"),
                                         remaining: 0, limit: 0))
    expect(check(plan(domains: 0)).ok).to be(true)
  end

  it "never limits the entities and pages a build writes" do
    expect(described_class::Plan.members).to eq(%i[domains logins signup])
  end

  it "never blocks the platform owner's workspace on quota" do
    platform = ensure_platform_customer
    set_free_plan_limits("domain" => 0)

    expect(check(plan(domains: 10_000), tenant: platform).ok).to be(true)
  end

  it "blocks logins the workspace cannot give, and only when the build asks for them" do
    authentication!(customer, status: :suspended)

    expect(codes(check(plan(logins: true)).blockers)).to eq(["logins_unavailable"])
    expect(check(plan).ok).to be(true)
  end

  it "warns, without blocking, that a sign-up journey stays a draft while sign-up is off" do
    authentication!(customer, signup: false)
    result = check(plan(logins: true, signup: true))

    expect(result.ok).to be(true)
    expect(result.warnings.map { |issue| [issue.code, issue.message] })
      .to eq([["signup_disabled", I18n.t("operations.journeys.sign_up_disabled")]])
    expect(check(plan(logins: true)).warnings).to be_empty
  end

  it "judges a workspace by its own usage and settings, never another customer's" do
    domain_room = room("domain")
    create_list(:entity_domain, 2, customer: other)
    authentication!(other, signup: true)
    authentication!(customer, signup: false, status: :suspended)

    result = check(plan(domains: domain_room, logins: true, signup: true))

    expect(codes(result.blockers)).to eq(["logins_unavailable"])
    expect(check(plan(domains: domain_room)).ok).to be(true)
    expect(check(plan(logins: true, signup: true), tenant: other).ok).to be(true)
  end

  it "keeps the en and zh-CN messages in parity" do
    files = %w[en zh-CN].map { |locale| YAML.load_file(Rails.root.join("config/locales/ai_assistant_subsystems.#{locale}.yml")).fetch(locale) }
    flatten = lambda do |hash, prefix = nil|
      hash.flat_map { |key, value| value.is_a?(Hash) ? flatten.call(value, [prefix, key].compact.join(".")) : [[[prefix, key].compact.join("."), value]] }
    end
    english, chinese = files.map { |file| flatten.call(file).to_h }

    expect(chinese.keys).to match_array(english.keys)
    english.each { |key, value| expect(chinese[key].scan(/%\{\w+\}/).uniq.sort).to eq(value.scan(/%\{\w+\}/).uniq.sort), key }
  end
end
