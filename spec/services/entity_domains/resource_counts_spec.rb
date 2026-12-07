# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDomains::ResourceCounts do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }

  let!(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
  let!(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:foreign_domain) { create(:entity_domain, customer: other, name: "Foreign") }

  let!(:student) { create(:entity, customer: customer, name: "Student") }
  let!(:invoice) { create(:entity, customer: customer, name: "Invoice") }
  let!(:bridge) { create(:entity, customer: customer, name: "assoc_student_course", category: :bridge) }
  let!(:shared_unplaced) { create(:entity, :shared, name: "Country") }
  let!(:global_entity) { create(:entity, :shared, name: "GlobalA") }
  let!(:override_entity) { create(:entity, :shared, name: "GlobalB") }
  let!(:foreign_entity) { create(:entity, customer: other, name: "Foreign entity") }

  let!(:student_page) { create(:page, customer: customer, entity: student, name: "Student form") }
  let!(:invoice_page) { create(:page, customer: customer, entity: invoice, name: "Invoice form") }
  let!(:unplaced_page) { create(:page, customer: customer, entity: shared_unplaced, name: "Country form") }
  let!(:shared_page) { create(:page, :shared, entity: global_entity, name: "Overridden") }
  let!(:deleted_page) { create(:page, customer: customer, entity: student, name: "Gone").tap(&:soft_delete) }
  let!(:foreign_page) { create(:page, customer: other, entity: foreign_entity, name: "Theirs") }

  let!(:spanning) { create(:flowchart, customer: customer, name: "Span") }
  let!(:unbound_flowchart) { create(:flowchart, customer: customer, name: "Unused") }
  let!(:deleted_flowchart) { create(:flowchart, customer: customer, name: "Deleted").tap(&:soft_delete) }
  let!(:foreign_flowchart) { create(:flowchart, customer: other, name: "Theirs FC") }

  let!(:academics_journey) { create(:journey, customer: customer, entity_domain: academics, name: "Enrol") }
  let!(:commerce_journey) { create(:journey, customer: customer, entity_domain: commerce, name: "Bill") }
  let!(:foreign_journey) { create(:journey, customer: other, entity_domain: foreign_domain, name: "Theirs J") }

  before do
    place(student, academics)
    place(bridge, academics)
    place(invoice, commerce)
    place(global_entity, academics)
    place(override_entity, commerce)
    place(shared_unplaced, foreign_domain, customer: other)
    place(foreign_entity, foreign_domain, customer: other)

    Current.with_customer(customer) do
      loaded = Page.find(shared_page.id)
      loaded.entity_id = override_entity.id
      loaded.save!
    end

    student_page.update_column(:flowchart_id, spanning.id)
    invoice_page.update_column(:flowchart_id, spanning.id)
    foreign_page.update_column(:flowchart_id, foreign_flowchart.id)
  end

  def place(entity, domain, customer: self.customer)
    EntityDomainMembership.create!(customer: customer, entity_domain: domain, entity: entity)
  end

  def counts_for(cid) = described_class.call(customer_id: cid)

  def layout_counts_for(cid)
    entity_sections = EntityDomains::Layout.call(
      customer_id: cid,
      entities: Entity.where(customer_id: [cid, nil]).by_name.to_a
    )
    page_sections = EntityDomains::PageLayout.call(
      customer_id: cid,
      pages: Page.where(customer_id: [cid, nil]).by_name.to_a
    )
    flowchart_sections = EntityDomains::FlowchartLayout.call(
      customer_id: cid,
      flowcharts: Flowchart.where(customer_id: [cid, nil]).by_name.to_a
    )
    journey_sections = EntityDomains::JourneyLayout.call(
      customer_id: cid,
      journeys: Journey.for_customer(cid).by_name.to_a
    )

    keys = EntityDomain.for_customer(cid).pluck(:id).map(&:to_s) + ["ungrouped"]
    keys.index_with do |key|
      domain_id = key == "ungrouped" ? nil : key.to_i
      described_class::Counts.new(
        entities: section_size(entity_sections, domain_id),
        pages: section_size(page_sections, domain_id),
        flowcharts: section_size(flowchart_sections, domain_id),
        journeys: section_size(journey_sections, domain_id)
      )
    end
  end

  def section_size(sections, domain_id)
    section = if domain_id.nil?
                sections.find(&:ungrouped?)
              else
                sections.find { |item| item.domain&.id == domain_id }
              end
    section&.items&.size || 0
  end

  def count_count_queries
    count = 0
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if QueryCounter::IGNORED_SQL_NAMES.include?(payload[:name].to_s) || payload[:cached]

      count += 1
    end
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    end
    count
  end

  it "matches each layout section size, including zeros and ungrouped" do
    expect(counts_for(customer.id)).to eq(layout_counts_for(customer.id))
  end

  it "keys every customer domain plus ungrouped, with a zero Counts constant" do
    counts = counts_for(customer.id)

    expect(counts.keys).to contain_exactly(academics.id.to_s, commerce.id.to_s, "ungrouped")
    expect(described_class::Counts::ZERO).to eq(
      described_class::Counts.new(entities: 0, pages: 0, flowcharts: 0, journeys: 0)
    )
    expect(counts.fetch("ungrouped").journeys).to eq(0)
  end

  it "does not instantiate Entity, Page, Flowchart, or Journey records" do
    [Entity, Page, Flowchart, Journey].each do |klass|
      allow(klass).to receive(:instantiate).and_call_original
    end

    counts_for(customer.id)

    [Entity, Page, Flowchart, Journey].each do |klass|
      expect(klass).not_to have_received(:instantiate)
    end
  end

  it "ignores another customer's domains and rows" do
    ours = counts_for(customer.id)
    theirs = counts_for(other.id)

    expect(ours.keys).not_to include(foreign_domain.id.to_s)
    expect(theirs.keys).to contain_exactly(foreign_domain.id.to_s, "ungrouped")
    expect(ours).to eq(layout_counts_for(customer.id))
    expect(theirs).to eq(layout_counts_for(other.id))
  end

  it "issues a constant number of queries as rows grow" do
    baseline = count_count_queries { counts_for(customer.id) }

    3.times do |index|
      entity = create(:entity, customer: customer, name: "Extra #{index}")
      place(entity, academics)
      page = create(:page, customer: customer, entity: entity, name: "Extra page #{index}")
      flowchart = create(:flowchart, customer: customer, name: "Extra fc #{index}")
      page.update_column(:flowchart_id, flowchart.id)
      create(:journey, customer: customer, entity_domain: academics, name: "Extra journey #{index}")
    end

    grown = count_count_queries { counts_for(customer.id) }
    expect(grown).to eq(baseline)
    expect(baseline).to eq(6)
  end
end
