# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDomains::FlowchartLayout do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:student) { create(:entity, customer: customer, name: "Student") }
  let!(:invoice) { create(:entity, customer: customer, name: "Invoice") }

  def place(entity, domain)
    EntityDomains::Memberships.place!(entity, domain)
  end

  def bind(page, flowchart)
    page.update_column(:flowchart_id, flowchart.id)
    page
  end

  def layout(flowcharts)
    described_class.call(customer_id: customer.id, flowcharts: flowcharts)
  end

  def names(section) = section.items.map { |item| item.flowchart.name }

  def item_for(section, flowchart)
    section.items.find { |item| item.flowchart == flowchart }
  end

  def bound(*pages)
    pages.map { |page| described_class::BoundPage.new(id: page.id, name: page.name) }
  end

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

  it "orders domains by name, keeps empty domains, and puts ungrouped flowcharts last" do
    academics
    place(invoice, commerce)
    grouped = create(:flowchart, customer: customer, name: "Invoice save")
    bind(create(:page, customer: customer, entity: invoice, name: "Invoice form"), grouped)
    unbound = create(:flowchart, customer: customer, name: "Unused")

    sections = layout([grouped, unbound])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics", "Commerce", nil])
    expect(sections.first.items).to eq([])
    expect(names(sections[1])).to eq(["Invoice save"])
    expect(names(sections.last)).to eq(["Unused"])
    expect(sections.last).to be_ungrouped
  end

  it "omits the trailing ungrouped section when every flowchart sits only in domains" do
    place(student, academics)
    flowchart = create(:flowchart, customer: customer, name: "Enrol")
    bind(create(:page, customer: customer, entity: student, name: "Enrol form"), flowchart)

    sections = layout([flowchart])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics"])
    expect(sections.find(&:ungrouped?)).to be_nil
  end

  it "keeps the caller's flowchart order inside a section" do
    place(student, academics)
    zeta = create(:flowchart, customer: customer, name: "Zeta")
    alpha = create(:flowchart, customer: customer, name: "Alpha")
    bind(create(:page, customer: customer, entity: student, name: "Zeta form"), zeta)
    bind(create(:page, customer: customer, entity: student, name: "Alpha form"), alpha)

    expect(names(layout([zeta, alpha]).first)).to eq(["Zeta", "Alpha"])
  end

  it "repeats a flowchart in every domain its bound pages span, with per-section pages" do
    place(student, academics)
    place(invoice, commerce)
    flowchart = create(:flowchart, customer: customer, name: "Shared save")
    invoice_page = bind(create(:page, customer: customer, entity: invoice, name: "Invoice form"), flowchart)
    student_page = bind(create(:page, customer: customer, entity: student, name: "Student form"), flowchart)

    sections = layout([flowchart])
    academics_item = item_for(sections.find { |section| section.domain == academics }, flowchart)
    commerce_item = item_for(sections.find { |section| section.domain == commerce }, flowchart)

    expect(academics_item.pages).to eq(bound(student_page))
    expect(commerce_item.pages).to eq(bound(invoice_page))
    expect(academics_item.domain_count).to eq(2)
    expect(commerce_item.domain_count).to eq(2)
    expect(sections.find(&:ungrouped?)).to be_nil
  end

  it "lists bound pages in a section by name" do
    place(student, academics)
    flowchart = create(:flowchart, customer: customer, name: "Enrol")
    zeta = bind(create(:page, customer: customer, entity: student, name: "Zeta"), flowchart)
    alpha = bind(create(:page, customer: customer, entity: student, name: "Alpha"), flowchart)

    expect(item_for(layout([flowchart]).first, flowchart).pages).to eq(bound(alpha, zeta))
  end

  it "puts an unbound flowchart in ungrouped with no pages and domain_count 0" do
    academics
    flowchart = create(:flowchart, customer: customer, name: "Unused")

    item = item_for(layout([flowchart]).find(&:ungrouped?), flowchart)
    expect(item.pages).to eq([])
    expect(item.domain_count).to eq(0)
  end

  it "also appears in ungrouped when some bound pages sit in no domain" do
    place(student, academics)
    flowchart = create(:flowchart, customer: customer, name: "Mixed")
    placed = bind(create(:page, customer: customer, entity: student, name: "Placed"), flowchart)
    loose = bind(create(:page, customer: customer, entity: invoice, name: "Loose"), flowchart)

    sections = layout([flowchart])
    domain_item = item_for(sections.find { |section| section.domain == academics }, flowchart)
    ungrouped_item = item_for(sections.find(&:ungrouped?), flowchart)

    expect(domain_item.pages).to eq(bound(placed))
    expect(domain_item.domain_count).to eq(1)
    expect(ungrouped_item.pages).to eq(bound(loose))
    expect(ungrouped_item.domain_count).to eq(1)
  end

  it "ignores a deleted bound page" do
    place(student, academics)
    flowchart = create(:flowchart, customer: customer, name: "Enrol")
    live = bind(create(:page, customer: customer, entity: student, name: "Live"), flowchart)
    gone = bind(create(:page, customer: customer, entity: student, name: "Gone"), flowchart)
    gone.soft_delete

    item = item_for(layout([flowchart]).find { |section| section.domain == academics }, flowchart)
    expect(item.pages).to eq(bound(live))
  end

  it "counts a shared page the customer can see" do
    shared_entity = create(:entity, :shared, name: "Country")
    place(shared_entity, commerce)
    flowchart = create(:flowchart, customer: customer, name: "Country save")
    page = bind(create(:page, :shared, entity: shared_entity, name: "Country form"), flowchart)

    item = item_for(layout([flowchart]).find { |section| section.domain == commerce }, flowchart)
    expect(item.pages).to eq(bound(page))
    expect(item.domain_count).to eq(1)
  end

  it "uses the customer's shared-page override head, not the global binding" do
    global = create(:entity, :shared, name: "GlobalA")
    override = create(:entity, :shared, name: "GlobalB")
    place(global, academics)
    place(override, commerce)
    flowchart = create(:flowchart, customer: customer, name: "Overridden save")
    page = create(:page, :shared, entity: global, name: "Overridden form")
    Current.with_customer(customer) do
      loaded = Page.find(page.id)
      loaded.entity_id = override.id
      loaded.save!
    end
    bind(page, flowchart)

    sections = layout([flowchart])
    commerce_item = item_for(sections.find { |section| section.domain == commerce }, flowchart)
    expect(commerce_item.pages).to eq(bound(page))
    expect(commerce_item.domain_count).to eq(1)
    expect(item_for(sections.find { |section| section.domain == academics }, flowchart)).to be_nil
  end

  it "ignores another customer's domains, memberships, and bound pages" do
    other = create(:customer)
    other_domain = create(:entity_domain, customer: other, name: "Foreign")
    shared_entity = create(:entity, :shared, name: "Country")
    EntityDomains::Memberships.place!(shared_entity, other_domain)
    flowchart = create(:flowchart, customer: customer, name: "Ours")
    bind(create(:page, customer: other, entity: shared_entity, name: "Theirs"), flowchart)

    Current.with_customer(other) do
      sections = layout([flowchart])
      expect(sections.map(&:domain)).not_to include(other_domain)
      item = item_for(sections.find(&:ungrouped?), flowchart)
      expect(item.pages).to eq([])
      expect(item.domain_count).to eq(0)
    end
  end

  it "loads bound pages and domain placements without per-flowchart queries" do
    place(student, academics)
    flowcharts = Array.new(3) do |index|
      flowchart = create(:flowchart, customer: customer, name: "F#{index}")
      bind(create(:page, customer: customer, entity: student, name: "P#{index}"), flowchart)
      flowchart
    end

    sqls = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if QueryCounter::IGNORED_SQL_NAMES.include?(payload[:name].to_s) || payload[:cached]

      sqls << payload[:sql].to_s
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      described_class.call(customer_id: customer.id, flowcharts: flowcharts)
    end

    expect(sqls.count { |sql| sql.match?(/FROM ["']?entity_domains/i) }).to eq(1)
    expect(sqls.count { |sql| sql.match?(/FROM ["']?entity_domain_memberships/i) }).to eq(1)
    expect(sqls.count { |sql| sql.include?("flowchart_id") }).to eq(1)
  end

  it "issues a constant number of queries as the flowchart list grows" do
    place(student, academics)
    flowcharts = Array.new(3) do |index|
      flowchart = create(:flowchart, customer: customer, name: "F#{index}")
      bind(create(:page, customer: customer, entity: student, name: "P#{index}"), flowchart)
      flowchart
    end

    one = count_layout_queries { layout(flowcharts.take(1)) }
    three = count_layout_queries { layout(flowcharts) }
    expect(three).to eq(one)
  end
end
