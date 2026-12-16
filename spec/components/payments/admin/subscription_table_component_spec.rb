# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Admin::SubscriptionTableComponent, type: :component do
  let(:member) do
    Authentication::User.new(id: 7, email: "ada@example.com", first_name: "Ada", last_name: "Lovelace")
  end
  let(:active_sub) do
    Payments::Subscription.new(
      id: 1, customer_id: 99, provider: "stripe", plan_name: "Pro Monthly",
      amount: 29.99, currency: "usd", cycle: "monthly", status: "active",
      next_charge_at: Time.zone.parse("2026-07-21")
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
  end
  let(:pending_sub) do
    Payments::Subscription.new(
      id: 2, customer_id: 99, provider: "wechat_pay", plan_name: "WeChat Monthly",
      amount: 9.00, currency: "cny", cycle: "monthly", status: "pending_sign", next_charge_at: nil
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
  end
  let(:paused_sub) do
    Payments::Subscription.new(
      id: 3, customer_id: 99, provider: "paypal", plan_name: "PayPal Yearly",
      amount: 99.00, currency: "usd", cycle: "yearly", status: "paused",
      next_charge_at: Time.zone.parse("2026-08-01")
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
  end
  let(:cancelled_sub) do
    Payments::Subscription.new(
      id: 4, customer_id: 99, provider: "stripe", plan_name: "Ended",
      amount: 10.00, currency: "usd", cycle: "monthly", status: "cancelled", next_charge_at: nil
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
  end
  let(:new_url) { "/99/admin/modules/payments/subscriptions/new" }

  def show_url_for(sub)
    "/99/admin/modules/payments/subscriptions/#{sub.id}"
  end

  def render_table(subscriptions)
    render_inline described_class.new(
      subscriptions: subscriptions,
      show_url_for: method(:show_url_for),
      new_url: new_url
    )
  end

  it "renders a New subscription button and empty state" do
    render_table([])
    expect(page).to have_link("New subscription", href: new_url)
    expect(page).to have_text("No subscriptions yet")
    expect(page).not_to have_css("table tbody tr.table-row")
  end

  it "renders member, plan, provider, amount, cycle, status, next charge, and a View link" do
    render_table([active_sub])
    expect(page).to have_text("Ada Lovelace (ada@example.com)")
    expect(page).to have_text("Pro Monthly")
    expect(page).to have_text("Credit / Debit Card (Stripe)")
    expect(page).to have_text("Monthly")
    expect(page).to have_text("Active")
    expect(page).to have_text(I18n.l(Date.new(2026, 7, 21), format: :long))
    expect(page).to have_link(I18n.t("common.actions.view"), href: show_url_for(active_sub))
  end

  %w[pending_sign active paused cancelled].each do |status|
    it "renders the #{status} badge" do
      sub = Payments::Subscription.new(
        id: 10, customer_id: 99, provider: "stripe", plan_name: "Pro Monthly",
        amount: 29.99, currency: "usd", cycle: "monthly", status: status,
        next_charge_at: Time.zone.parse("2026-07-21")
      ).tap { |s| allow(s).to receive(:user).and_return(member) }
      render_table([sub])
      expect(page).to have_css("[data-subscription-status='#{status}']")
      expect(page).to have_text(I18n.t("comp_payments.member.subscriptions.statuses.#{status}"))
    end
  end

  it "renders mobile cards and a desktop table" do
    render_table([active_sub, pending_sub, paused_sub, cancelled_sub])
    expect(page).to have_css("ul.md\\:hidden li[data-subscription-id]")
    expect(page).to have_css(".hidden.md\\:block table")
    expect(page).to have_text("WeChat Pay (China)")
    expect(page).to have_text("PayPal")
  end

  it "falls back to the provider key when the gateway is unknown" do
    unknown = Payments::Subscription.new(
      id: 11, customer_id: 99, provider: "unknown_psp", plan_name: "Mystery",
      amount: 1.00, currency: "usd", cycle: "monthly", status: "active",
      next_charge_at: Time.zone.parse("2026-07-21")
    ).tap { |s| allow(s).to receive(:user).and_return(member) }
    render_table([unknown])
    expect(page).to have_text("unknown_psp")
  end

  it "localizes the table in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_table([pending_sub])
      expect(page).to have_link(I18n.t("comp_payments.admin.subscriptions.new"))
      expect(page).to have_text(I18n.t("comp_payments.member.subscriptions.statuses.pending_sign"))
      expect(page).not_to have_css(".translation_missing")
    end
  end
end
