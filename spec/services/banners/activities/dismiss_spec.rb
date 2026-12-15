# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Activities::Dismiss do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:now) { Time.zone.parse("2026-12-15 12:00:00") }
  let(:context) { Banners::Context.new(user: admin, customer: customer, now: now) }

  def dismissible(key, ttl: 7.days)
    Banners::Message.new(
      key: key, source: :stub, severity: :info, body: key,
      dismissal: Banners::Dismissal.new(label: "Hide", ttl: ttl)
    )
  end

  def sticky(key)
    Banners::Message.new(key: key, source: :stub, severity: :warning, body: key)
  end

  it "dismisses a visible dismissible message with a TTL expiry" do
    message = dismissible("src-one", ttl: 7.days)
    allow(Banners::Resolver).to receive(:collect).with(context).and_return([ message ])

    result = described_class.call(context: context, key: "src-one")

    expect(result.status).to eq(:dismissed)
    expect(result.message).to eq(message)
    row = BannerDismissal.find_by!(customer_id: customer.id, user_id: admin.id, banner_key: "src-one")
    expect(row.expires_at).to eq(now + 7.days)
  end

  it "stores a permanent dismissal as a nil expires_at" do
    allow(Banners::Resolver).to receive(:collect).with(context).and_return([ dismissible("src-perm", ttl: nil) ])

    described_class.call(context: context, key: "src-perm")

    expect(BannerDismissal.find_by!(banner_key: "src-perm").expires_at).to be_nil
  end

  it "refreshes expires_at when the same viewer dismisses again" do
    allow(Banners::Resolver).to receive(:collect).with(context).and_return([ dismissible("src-ttl", ttl: 7.days) ])
    described_class.call(context: context, key: "src-ttl")

    later = Banners::Context.new(user: admin, customer: customer, now: now + 1.hour)
    allow(Banners::Resolver).to receive(:collect).with(later).and_return([ dismissible("src-ttl", ttl: 7.days) ])
    described_class.call(context: later, key: "src-ttl")

    expect(BannerDismissal.count).to eq(1)
    expect(BannerDismissal.first.expires_at).to eq(now + 1.hour + 7.days)
  end

  it "does not write a row for a non-dismissible or unknown key" do
    allow(Banners::Resolver).to receive(:collect).with(context).and_return([ sticky("src-sticky") ])

    expect(described_class.call(context: context, key: "src-sticky")).to have_attributes(status: :not_found, message: nil)
    expect(described_class.call(context: context, key: "forged-key")).to have_attributes(status: :not_found, message: nil)
    expect(BannerDismissal.count).to eq(0)
  end

  it "keys the row by customer and user so another tenant or viewer is unaffected" do
    other_customer = create(:customer)
    other_admin = create(:user, :admin, customer: customer)
    allow(Banners::Resolver).to receive(:collect).with(context).and_return([ dismissible("src-one", ttl: nil) ])

    described_class.call(context: context, key: "src-one")

    expect(BannerDismissal.active_keys(user_id: admin.id, customer_id: customer.id, now: now))
      .to eq(Set.new(%w[src-one]))
    expect(BannerDismissal.active_keys(user_id: other_admin.id, customer_id: customer.id, now: now)).to eq(Set.new)
    expect(BannerDismissal.active_keys(user_id: admin.id, customer_id: other_customer.id, now: now)).to eq(Set.new)
  end
end
