# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::Navigation::Sections do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:sales)    { create(:entity_domain, customer: customer, name: "sales") }
  let_it_be(:academics) { create(:entity_domain, customer: customer, name: "Academics") }

  def item(key, domain_id = nil)
    Member::Navigation::Item.new(key: key, label: key.to_s, icon: :home, domain_id: domain_id,
                                 path: ->(c) { "/#{c.id}/member" }, visible: ->(_) { true })
  end

  def sections(items) = described_class.call(items, customer: customer)

  it "leads with the items outside a domain, then one section per domain by name" do
    result = sections([item(:home), item(:deal, sales.id), item(:course, academics.id), item(:payments)])

    expect(result.map(&:key)).to eq([:lead, :"domain_#{academics.id}", :"domain_#{sales.id}"])
    expect(result.map(&:label)).to eq([nil, "Academics", "sales"])
    expect(result.first).to be_lead
    expect(result.last).not_to be_lead
    expect(result.first.items.map(&:key)).to eq(%i[home payments])
  end

  it "keeps the menu order inside a section" do
    result = sections([item(:enrol, academics.id), item(:student, academics.id), item(:enrolment, academics.id)])

    expect(result.map(&:key)).to eq([:"domain_#{academics.id}"])
    expect(result.first.items.map(&:key)).to eq(%i[enrol student enrolment])
  end

  it "skips the lead section when every item belongs to a domain" do
    expect(sections([item(:course, academics.id)]).map(&:key)).to eq([:"domain_#{academics.id}"])
  end

  it "files an item under a domain the customer does not have in the lead section" do
    foreign = create(:entity_domain, customer: create(:customer), name: "Other")

    result = sections([item(:home), item(:leak, foreign.id), item(:missing, 0)])

    expect(result.map(&:key)).to eq([:lead])
    expect(result.first.items.map(&:key)).to eq(%i[home leak missing])
  end

  it "looks domains up without a query when no item has one" do
    expect(EntityDomain).not_to receive(:for_customer)

    expect(sections([item(:home)]).map(&:key)).to eq([:lead])
  end

  it "returns nothing for an empty menu" do
    expect(sections([])).to eq([])
  end
end
