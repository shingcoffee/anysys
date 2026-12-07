# frozen_string_literal: true

require "rails_helper"

RSpec.describe EntityDomains::PageLayout do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:student) { create(:entity, customer: customer, name: "Student") }
  let!(:invoice) { create(:entity, customer: customer, name: "Invoice") }

  def place(entity, domain)
    EntityDomains::Memberships.place!(entity, domain)
  end

  def layout(pages)
    described_class.call(customer_id: customer.id, pages: pages)
  end

  def names(section) = section.items.map { |item| item.page.name }

  def processing(id, name)
    described_class::Processing.new(id: id, name: name)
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

  it "orders domains by name, keeps empty domains, and puts ungrouped pages last" do
    academics
    place(invoice, commerce)
    grouped = create(:page, customer: customer, entity: invoice, name: "Invoice form")
    orphan = create(:page, customer: customer, entity: student, name: "Loose")

    sections = layout([grouped, orphan])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics", "Commerce", nil])
    expect(sections.first.items).to eq([])
    expect(names(sections[1])).to eq(["Invoice form"])
    expect(names(sections.last)).to eq(["Loose"])
    expect(sections.last).to be_ungrouped
  end

  it "omits the trailing ungrouped section when every page sits in a domain" do
    place(student, academics)
    page = create(:page, customer: customer, entity: student, name: "Enrol")

    sections = layout([page])
    expect(sections.map { |section| section.domain&.name }).to eq(["Academics"])
    expect(sections.find(&:ungrouped?)).to be_nil
  end

  it "ungroups a page bound to an unplaced entity or to no entity" do
    place(invoice, commerce)
    unplaced = create(:page, customer: customer, entity: student, name: "Unplaced")
    orphan = create(:page, customer: customer, entity: invoice, name: "Orphan")
    orphan.entity_id = nil
    orphan.save!(validate: false)

    expect(names(layout([unplaced, orphan]).find(&:ungrouped?))).to eq(["Unplaced", "Orphan"])
  end

  it "keeps the caller's page order inside a section" do
    place(student, academics)
    zeta = create(:page, customer: customer, entity: student, name: "Zeta")
    alpha = create(:page, customer: customer, entity: student, name: "Alpha")

    expect(names(layout([zeta, alpha]).first)).to eq(["Zeta", "Alpha"])
  end

  it "places a bridge page by the bridge entity's membership" do
    bridge = create(:entity, customer: customer, name: "assoc_student_course", category: :bridge)
    place(bridge, academics)
    page = create(:page, customer: customer, entity: bridge, name: "Bridge form")

    expect(layout([page]).find { |section| section.domain == academics }.items.map(&:page)).to eq([page])
  end

  it "places a shared page by this customer's membership of its effective entity" do
    shared_entity = create(:entity, :shared, name: "Country")
    place(shared_entity, commerce)
    page = create(:page, :shared, entity: shared_entity, name: "Country form")

    expect(names(layout([page]).find { |section| section.domain == commerce })).to eq(["Country form"])
  end

  it "uses the customer's shared-page override head, not the global binding" do
    global = create(:entity, :shared, name: "GlobalA")
    override = create(:entity, :shared, name: "GlobalB")
    place(global, academics)
    place(override, commerce)
    page = create(:page, :shared, entity: global, name: "Overridden")
    Current.with_customer(customer) do
      loaded = Page.find(page.id)
      loaded.entity_id = override.id
      loaded.save!
    end

    sections = layout([page])
    expect(names(sections.find { |section| section.domain == commerce })).to eq(["Overridden"])
    expect(sections.find { |section| section.domain == academics }.items).to eq([])
  end

  it "ignores another customer's domains, memberships, and pages" do
    other = create(:customer)
    other_domain = create(:entity_domain, customer: other, name: "Foreign")
    shared_entity = create(:entity, :shared, name: "Country")
    EntityDomains::Memberships.place!(shared_entity, other_domain)
    ours = create(:page, customer: customer, entity: student, name: "Ours")
    foreign = create(:page, customer: other, entity: shared_entity, name: "Theirs")

    Current.with_customer(other) do
      sections = layout([ours, foreign])
      expect(sections.map(&:domain)).not_to include(other_domain)
      expect(names(sections.find(&:ungrouped?))).to eq(["Ours", "Theirs"])
    end
  end

  it "attaches the bound flowchart as processing id and name, including a shared one" do
    place(student, academics)
    owned = create(:flowchart, customer: customer, name: "Enrol save")
    owned_page = create(:page, customer: customer, entity: student, name: "Enrol")
    owned_page.update_column(:flowchart_id, owned.id)
    shared = create(:flowchart, :shared_type, name: "Shared save")
    shared_page = create(:page, customer: customer, entity: student, name: "Shared form")
    shared_page.update_column(:flowchart_id, shared.id)

    items = layout([owned_page, shared_page]).first.items
    expect(items.map(&:processing)).to eq([
      processing(owned.id, "Enrol save"),
      processing(shared.id, "Shared save")
    ])
  end

  it "nils processing when the bound flowchart is deleted or owned by another tenant" do
    place(student, academics)
    page = create(:page, customer: customer, entity: student, name: "Enrol")

    gone = create(:flowchart, customer: customer, name: "Gone")
    page.update_column(:flowchart_id, gone.id)
    gone.update_column(:status, :deleted)
    expect(layout([page]).first.items.first.processing).to be_nil

    foreign = create(:flowchart, customer: create(:customer), name: "Foreign")
    page.update_column(:flowchart_id, foreign.id)
    expect(layout([page]).first.items.first.processing).to be_nil
  end

  it "issues a constant number of queries as the page list grows" do
    place(student, academics)
    pages = Array.new(3) do |index|
      flowchart = create(:flowchart, customer: customer, name: "Save #{index}")
      create(:page, customer: customer, entity: student, name: "P#{index}").tap do |page|
        page.update_column(:flowchart_id, flowchart.id)
      end
    end

    one = count_layout_queries { layout(pages.take(1)) }
    three = count_layout_queries { layout(pages) }
    expect(three).to eq(one)
  end
end
