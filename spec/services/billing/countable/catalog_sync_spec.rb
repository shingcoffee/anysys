# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Countable::CatalogSync do
  it "keeps an enabled non-core item and preserves explicit core labels" do
    storage = Billing::CountableItem.create!(key: "storage", label: "Storage", enabled: true)
    described_class.call
    domain = Billing::CountableItem.find_by!(key: "domain")
    domain.update!(label: "Custom domain label")
    described_class.call
    expect(storage.reload.enabled).to be(true)
    expect(domain.reload.label).to eq("Custom domain label")
    expect(Billing::CountableItem.where(key: Billing::Countable::Registry.keys).count).to eq(8)
  end

  it "seeds each item's category and period from its definition" do
    described_class.call
    expect(Billing::CountableItem.find_by!(key: "email")).to have_attributes(period: "monthly", category: "Communications")
    expect(Billing::CountableItem.find_by!(key: "payment")).to have_attributes(period: "monthly", category: "Commerce")
    expect(Billing::CountableItem.find_by!(key: "domain")).to have_attributes(period: "total", category: "Content")
  end

  it "positions new rows in registry order" do
    expect(described_class.call.pluck(:key)).to eq(%w[user member payment email sms ai_conversation domain website_page])
  end

  it "never moves a row an admin has repositioned" do
    described_class.call
    Billing::CountableItem.find_by!(key: "user").update!(position: 99)
    expect(described_class.call.pluck(:key).last).to eq("user")
  end
end
