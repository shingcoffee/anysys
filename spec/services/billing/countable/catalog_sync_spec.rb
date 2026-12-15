# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Countable::CatalogSync do
  it "keeps an enabled non-core item and preserves explicit core labels" do
    storage = Billing::CountableItem.create!(key: "storage", label: "Storage", enabled: true)
    described_class.call
    page = Billing::CountableItem.find_by!(key: "page")
    page.update!(label: "Custom page label")
    described_class.call
    expect(storage.reload.enabled).to be(true)
    expect(page.reload.label).to eq("Custom page label")
    expect(Billing::CountableItem.where(key: Billing::Countable::Registry.keys).count).to eq(10)
  end

  it "seeds each item's category and period from its definition" do
    described_class.call
    expect(Billing::CountableItem.find_by!(key: "email")).to have_attributes(period: "monthly", category: "Communications")
    expect(Billing::CountableItem.find_by!(key: "payment")).to have_attributes(period: "monthly", category: "Commerce")
    expect(Billing::CountableItem.find_by!(key: "domain")).to have_attributes(period: "total", category: "Content")
  end
end
