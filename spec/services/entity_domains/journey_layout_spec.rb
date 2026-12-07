# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDomains::JourneyLayout do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }

  def layout(journeys)
    described_class.call(customer_id: customer.id, journeys: journeys)
  end

  def names(section) = section.items.map { |item| item.journey.name }

  def count_layout_queries
    count = 0
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if payload[:name].to_s == "SCHEMA" || payload[:cached]

      count += 1
    end
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    end
    count
  end

  it "orders domains by name, keeps empty domains, and puts ungrouped journeys last" do
    academics
    grouped = create(:journey, customer: customer, entity_domain: commerce, name: "Invoice path")
    # belongs_to :entity_domain, so a foreign domain id is the ungrouped case.
    foreign = create(:entity_domain, customer: create(:customer), name: "Foreign")
    orphan = create(:journey, customer: customer, entity_domain: foreign, name: "Loose")

    sections = layout([grouped, orphan])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics", "Commerce", nil])
    expect(sections.first.items).to eq([])
    expect(names(sections[1])).to eq(["Invoice path"])
    expect(names(sections.last)).to eq(["Loose"])
    expect(sections.last).to be_ungrouped
  end

  it "omits the trailing ungrouped section when every journey sits in a domain" do
    journey = create(:journey, customer: customer, entity_domain: academics, name: "Enrol")

    sections = layout([journey])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics"])
    expect(sections.find(&:ungrouped?)).to be_nil
  end

  it "keeps the caller's journey order inside a section" do
    zeta = create(:journey, customer: customer, entity_domain: academics, name: "Zeta")
    alpha = create(:journey, customer: customer, entity_domain: academics, name: "Alpha")

    expect(names(layout([zeta, alpha]).first)).to eq(["Zeta", "Alpha"])
  end

  it "still lists every domain when the journey list is empty" do
    academics
    commerce

    sections = layout([])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics", "Commerce"])
    expect(sections.find(&:ungrouped?)).to be_nil
  end

  it "ignores another customer's domains and ungroups their journeys" do
    other = create(:customer)
    other_domain = create(:entity_domain, customer: other, name: "Foreign")
    ours = create(:journey, customer: customer, entity_domain: academics, name: "Ours")
    foreign = create(:journey, customer: other, entity_domain: other_domain, name: "Theirs")

    Current.with_customer(other) do
      sections = layout([ours, foreign])
      expect(sections.map(&:domain)).not_to include(other_domain)
      expect(names(sections.find { |section| section.domain == academics })).to eq(["Ours"])
      expect(names(sections.find(&:ungrouped?))).to eq(["Theirs"])
    end
  end

  it "loads domains in one query regardless of journey count" do
    journeys = Array.new(3) do |index|
      create(:journey, customer: customer, entity_domain: academics, name: "J#{index}")
    end

    sqls = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if QueryCounter::IGNORED_SQL_NAMES.include?(payload[:name].to_s) || payload[:cached]

      sqls << payload[:sql].to_s
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      described_class.call(customer_id: customer.id, journeys: journeys)
    end

    expect(sqls.count { |sql| sql.match?(/FROM ["']?entity_domains/i) }).to eq(1)
    expect(sqls.size).to eq(1)
  end

  it "issues a constant number of queries as the journey list grows" do
    journeys = Array.new(3) do |index|
      create(:journey, customer: customer, entity_domain: academics, name: "J#{index}")
    end

    one = count_layout_queries { layout(journeys.take(1)) }
    three = count_layout_queries { layout(journeys) }
    expect(three).to eq(one)
  end
end
