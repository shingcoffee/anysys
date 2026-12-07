# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Journeys::DomainWorkspaceComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics", description: "Courses and students") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:enrol) { create(:journey, customer: customer, entity_domain: academics, name: "Enrolment", key: "enrolment", description: "Student intake") }
  let!(:live) { create(:journey, :launched, customer: customer, entity_domain: academics, name: "Graduation", key: "graduation") }
  let(:base) { "/#{customer.id}/admin/maintenance/journeys" }

  before { allow(vc_test_controller).to receive(:current_user).and_return(double(platform_owner?: true)) }

  def journey_item(record)
    EntityDomains::JourneyLayout::Item.new(journey: record)
  end

  def section(domain, journeys)
    EntityDomains::Layout::Section.new(domain: domain, items: journeys.map { |record| journey_item(record) })
  end

  def resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0)
    EntityDomains::ResourceCounts::Counts.new(entities:, pages:, flowcharts:, journeys:)
  end

  def default_tab_counts
    {
      academics.id.to_s => resource_counts(entities: 1, pages: 2, flowcharts: 3, journeys: 4),
      commerce.id.to_s => resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0),
      "ungrouped" => resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 1)
    }
  end

  def render_workspace(selected: nil, query: nil, status: nil, sections: nil, locale: :en,
                       tab_counts: default_tab_counts)
    sections ||= [
      section(academics, [enrol, live]),
      section(commerce, []),
      section(nil, [])
    ]
    I18n.with_locale(locale) do
      render_inline(described_class.new(sections: sections, customer_id: customer.id,
                                        selected: selected, query: query, status: status,
                                        tab_counts: tab_counts))
    end
  end

  def tab_count(key) = page.find("[data-role='domain-resource-tabs'] [data-tab='#{key}'] [data-role='tab-count']").text

  def listed_names
    page.all("[data-role='journey-list'] table tbody tr").map { |row| row.first("a").text }
  end

  it "lists domains in the rail with journey counts and a trailing ungrouped entry" do
    render_workspace

    expect(page).to have_css("[data-domain-workspace='journeys']")
    expect(page).to have_css("turbo-frame#journey-domains")
    rail = page.find("nav[aria-label='#{I18n.t("maint_core.entity_domains.index.navigator_label")}'] .card")
    expect(rail.all("[data-domain-key]").map { |link| link["data-domain-key"] })
      .to eq([academics.id.to_s, commerce.id.to_s, "ungrouped"])
    expect(rail.find("[data-domain-key='#{academics.id}']")).to have_text(I18n.t("maint_core.entity_domains.workspace.journey_count", count: 2))
    expect(rail.find("[data-domain-key='#{academics.id}']")["aria-current"]).to eq("page")
  end

  it "shows the selected domain's header, journeys tab, list and actions" do
    render_workspace(selected: academics.id)

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: "Academics")
    expect(header).to have_text("Courses and students")
    expect(header).to have_text(I18n.t("maint_core.entity_domains.workspace.journey_count", count: 2))
    expect(header).to have_text(I18n.t("maint_core.domain_workspace.stats.launched_count", count: 1))
    expect(header).to have_text(I18n.t("maint_core.domain_workspace.stats.draft_count", count: 1))
    actions = header.find("[data-role='domain-identity-actions']")
    expect(actions.find_link(I18n.t("maint_core.entity_domains.index.edit_domain"))[:href])
      .to eq("/#{customer.id}/admin/maintenance/entity_domains/#{academics.id}/edit")
    expect(actions).to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    expect(header).to have_link(I18n.t("journeys.admin.generate"), href: "#{base}/generate?domain_id=#{academics.id}")
    expect(header).to have_link(I18n.t("journeys.admin.new"), href: "#{base}/new?domain_id=#{academics.id}")

    tabs = page.find("[data-role='domain-resource-tabs']")
    expect(tabs.find("[aria-current='page']")["data-tab"]).to eq("journeys")
    expect(tabs.find("[data-tab='journeys']")[:href]).to eq("#{base}?domain_id=#{academics.id}")
    expect(tabs.find("[data-tab='entities']")[:href]).to eq("/#{customer.id}/admin/maintenance/entities?domain_id=#{academics.id}")
    expect(tab_count("entities")).to eq("1")
    expect(tab_count("pages")).to eq("2")
    expect(tab_count("flowcharts")).to eq("3")
    expect(tab_count("journeys")).to eq("4")
    expect(page).not_to have_css("nav[aria-label='#{I18n.t('maint_core.entity_domains.views.label')}']")

    expect(listed_names).to contain_exactly("Enrolment", "Graduation")
    expect(page.find("[data-role='domain-journeys']")).to have_css("[data-role='journey-list']")
  end

  it "maps how the selected domain's journeys connect once it lists two" do
    render_workspace(selected: academics.id)

    map = page.find("[data-role='domain-journeys'] [data-role='journey-workflow-map']")
    expect(map).to have_text(I18n.t("journeys.admin.map.title"))
    expect(map).to have_text(I18n.t("journeys.admin.map.empty"))
  end

  it "searches by name, key and description and filters by status, keeping the domain in every link" do
    render_workspace(selected: academics.id, query: "ENROLMENT")
    expect(listed_names).to eq(["Enrolment"])
    expect(page.find("form[role='search']", visible: :all)).to have_css("input[name='domain_id'][value='#{academics.id}']", visible: :all)

    render_workspace(selected: academics.id, query: "GRADUATION")
    expect(listed_names).to eq(["Graduation"])

    render_workspace(selected: academics.id, query: "intake")
    expect(listed_names).to eq(["Enrolment"])

    render_workspace(selected: academics.id, status: "launched")
    expect(listed_names).to eq(["Graduation"])
    active = page.find("[role='group'] a[aria-current='true']")
    expect(active[:href]).to eq("#{base}?domain_id=#{academics.id}&status=launched")

    render_workspace(selected: academics.id, query: "nothing")
    expect(page).to have_text(I18n.t("maint_core.domain_workspace.journeys.no_matches"))
    expect(page).to have_link(I18n.t("maint_core.entity_domains.index.clear_filters"), href: "#{base}?domain_id=#{academics.id}")
  end

  it "ignores an unknown status" do
    render_workspace(selected: academics.id, status: "bogus")

    expect(listed_names).to contain_exactly("Enrolment", "Graduation")
  end

  it "describes the ungrouped section" do
    orphan = create(:journey, customer: customer, entity_domain: academics, name: "Loose")
    render_workspace(selected: "ungrouped", sections: [
      section(academics, []),
      section(nil, [orphan])
    ])

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: I18n.t("maint_core.entity_domains.workspace.not_in_domain"))
    expect(header).to have_text(I18n.t("maint_core.domain_workspace.journeys.not_in_domain_hint"))
    expect(header).not_to have_css("[data-role='domain-identity-actions']")
    expect(header).not_to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(header).not_to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    expect(header).not_to have_link(I18n.t("journeys.admin.new"))
    expect(header).not_to have_link(I18n.t("journeys.admin.generate"))
    expect(tab_count("journeys")).to eq("1")
    expect(listed_names).to eq(["Loose"])
  end

  it "says so when the chosen domain no longer exists" do
    render_workspace(selected: "999999")

    expect(page).to have_text(I18n.t("maint_core.entity_domains.index.domain_missing"))
    expect(page).not_to have_css("[data-role='domain-header']")
  end

  it "asks for a first domain outside the frame when the customer has none" do
    render_inline(described_class.new(sections: [], customer_id: customer.id))

    empty = page.find("[data-role='no-domains']")
    expect(empty).to have_text(I18n.t("maint_core.entity_domains.workspace.no_domains_title"))
    expect(empty).to have_link(I18n.t("maint_core.entity_domains.index.new_domain"))
    expect(page).not_to have_css("turbo-frame")
  end

  it "invites a first journey in an empty domain" do
    render_workspace(selected: commerce.id)

    empty = page.find("[data-role='domain-journeys']")
    expect(empty).to have_text(I18n.t("maint_core.domain_workspace.journeys.empty_domain"))
    expect(empty).to have_link(I18n.t("journeys.admin.new"), href: "#{base}/new?domain_id=#{commerce.id}")
    expect(empty).to have_link(I18n.t("journeys.admin.generate"), href: "#{base}/generate?domain_id=#{commerce.id}")
  end

  it "renders in zh-CN" do
    render_workspace(selected: academics.id, locale: :"zh-CN")

    expect(page).to have_text(I18n.t("journeys.admin.new", locale: :"zh-CN"))
    expect(page).to have_text(I18n.t("maint_core.nav.journeys", locale: :"zh-CN"))
  end
end
