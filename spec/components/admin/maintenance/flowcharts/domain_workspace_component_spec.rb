# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Flowcharts::DomainWorkspaceComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics", description: "Courses and students") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:enrol) { create(:flowchart, customer: customer, name: "Enrol", description: "Student intake") }
  let!(:live) { create(:flowchart, :launched_status, customer: customer, name: "Live report") }
  let(:base) { "/#{customer.id}/admin/maintenance/flowcharts" }

  before { allow(vc_test_controller).to receive(:current_user).and_return(double(platform_owner?: true)) }

  def bound_page(record)
    EntityDomains::FlowchartLayout::BoundPage.new(id: record.id, name: record.name)
  end

  def flowchart_item(flowchart, pages: [], domain_count: 1)
    EntityDomains::FlowchartLayout::Item.new(
      flowchart: flowchart,
      pages: pages.map { |page| bound_page(page) },
      domain_count: domain_count
    )
  end

  def section(domain, items)
    EntityDomains::Layout::Section.new(domain: domain, items: items)
  end

  def resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0)
    EntityDomains::ResourceCounts::Counts.new(entities:, pages:, flowcharts:, journeys:)
  end

  def default_tab_counts
    {
      academics.id.to_s => resource_counts(entities: 1, pages: 2, flowcharts: 3, journeys: 4),
      commerce.id.to_s => resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0),
      "ungrouped" => resource_counts(entities: 0, pages: 0, flowcharts: 1, journeys: 0)
    }
  end

  def render_workspace(selected: nil, query: nil, status: nil, sections: nil, locale: :en,
                       tab_counts: default_tab_counts)
    sections ||= [
      section(academics, [flowchart_item(enrol), flowchart_item(live)]),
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

  def flowchart_ids = page.all("[data-role='domain-flowcharts'] [data-flowchart-id]").map { |row| row["data-flowchart-id"].to_i }

  it "lists domains in the rail with flowchart counts" do
    render_workspace

    expect(page).to have_css("[data-domain-workspace='flowcharts']")
    rail = page.find("nav[aria-label='#{I18n.t("maint_core.entity_domains.index.navigator_label")}'] .card")
    expect(rail.all("[data-domain-key]").map { |link| link["data-domain-key"] })
      .to eq([academics.id.to_s, commerce.id.to_s, "ungrouped"])
    expect(rail.find("[data-domain-key='#{academics.id}']")).to have_text(I18n.t("maint_core.domain_workspace.stats.flowchart_count", count: 2))
    expect(rail.find("[data-domain-key='#{academics.id}']")["aria-current"]).to eq("page")
  end

  it "shows the selected domain's header, flowcharts tab and rows" do
    render_workspace(selected: academics.id)

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: "Academics")
    expect(header).to have_text("Courses and students")
    expect(header).to have_link(I18n.t("maint_core.flowcharts.index.new_flowchart"), href: "#{base}/new")
    actions = header.find("[data-role='domain-identity-actions']")
    expect(actions).to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(actions).to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    tabs = page.find("[data-role='domain-resource-tabs']")
    expect(tabs.find("[aria-current='page']")["data-tab"]).to eq("flowcharts")
    expect(tabs.find("[data-tab='pages']")[:href]).to eq("/#{customer.id}/admin/maintenance/pages?domain_id=#{academics.id}")
    expect(tab_count("entities")).to eq("1")
    expect(tab_count("pages")).to eq("2")
    expect(tab_count("flowcharts")).to eq("3")
    expect(tab_count("journeys")).to eq("4")
    expect(page).not_to have_css("nav[aria-label='#{I18n.t('maint_core.entity_domains.views.label')}']")
    expect(flowchart_ids).to contain_exactly(enrol.id, live.id)
    expect(page.find("[data-flowchart-id='#{live.id}']")).to have_text(I18n.t("common.status.launched"))
    expect(page.find("[data-flowchart-id='#{enrol.id}']")).to have_text(I18n.t("common.status.draft"))
  end

  it "badges a flowchart used in several domains and truncates used-by pages on desktop and mobile" do
    one = create(:page, customer: customer, name: "One")
    two = create(:page, customer: customer, name: "Two")
    three = create(:page, customer: customer, name: "Three")
    render_workspace(selected: academics.id, sections: [
      section(academics, [flowchart_item(enrol, pages: [one, two, three], domain_count: 2)]),
      section(commerce, [])
    ])

    row = page.find("[data-flowchart-id='#{enrol.id}']")
    expect(row).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.used_in_domains", count: 2))
    expect(row).to have_link("One", href: "/#{customer.id}/admin/maintenance/pages/#{one.id}")
    expect(row).to have_link("Two")
    expect(row).not_to have_link("Three")
    expect(row).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.more", count: 1))
    expect(row).to have_css("span.\\@4xl\\/records\\:hidden", text: I18n.t("maint_core.domain_workspace.flowcharts.more", count: 1))
  end

  it "says when a flowchart is not bound to a page in this domain" do
    render_workspace(selected: academics.id)

    row = page.find("[data-flowchart-id='#{enrol.id}']")
    expect(row).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.not_bound"))
    expect(row).to have_css("span.\\@4xl\\/records\\:hidden", text: I18n.t("maint_core.domain_workspace.flowcharts.not_bound"))
  end

  it "searches and filters by status, keeping the domain in every link" do
    render_workspace(selected: academics.id, query: "ENROL")
    expect(flowchart_ids).to eq([enrol.id])
    expect(page.find("form[role='search']", visible: :all)).to have_css("input[name='domain_id'][value='#{academics.id}']", visible: :all)

    render_workspace(selected: academics.id, status: "launched")
    expect(flowchart_ids).to eq([live.id])
    active = page.find("[role='group'] a[aria-current='true']")
    expect(active[:href]).to eq("#{base}?domain_id=#{academics.id}&status=launched")

    render_workspace(selected: academics.id, query: "nothing")
    expect(page).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.no_matches"))
    expect(page).to have_link(I18n.t("maint_core.entity_domains.index.clear_filters"), href: "#{base}?domain_id=#{academics.id}")
  end

  it "describes the ungrouped section" do
    shared = create(:flowchart, :shared_type, name: "Shared chart")
    render_workspace(selected: "ungrouped", sections: [
      section(academics, []),
      section(nil, [flowchart_item(shared)])
    ])

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: I18n.t("maint_core.entity_domains.workspace.not_in_domain"))
    expect(header).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.not_in_domain_hint"))
    expect(header).not_to have_css("[data-role='domain-identity-actions']")
    expect(header).not_to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(header).not_to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    expect(tab_count("flowcharts")).to eq("1")
    expect(page).to have_css(".badge", text: I18n.t("common.labels.shared"))
    expect(flowchart_ids).to eq([shared.id])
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

  it "invites a first flowchart in an empty domain" do
    render_workspace(selected: commerce.id)

    expect(page.find("[data-role='domain-flowcharts']")).to have_text(I18n.t("maint_core.domain_workspace.flowcharts.empty_domain"))
    expect(page).to have_link(I18n.t("maint_core.flowcharts.index.new_flowchart"), href: "#{base}/new")
  end

  it "hides copy and delete when the helper refuses them" do
    allow(vc_test_controller).to receive(:can_copy_definition?).and_return(false)
    allow(vc_test_controller).to receive(:can_destroy_definition?).and_return(false)
    render_workspace(selected: academics.id)

    row = page.find("[data-flowchart-id='#{enrol.id}']")
    expect(row).to have_link(I18n.t("common.actions.edit"), href: "#{base}/#{enrol.id}/edit")
    expect(row).to have_link(I18n.t("maint_core.nav.versions"), visible: :all)
    expect(row).not_to have_link(I18n.t("common.actions.copy"), visible: :all)
    expect(row).not_to have_link(I18n.t("common.actions.delete"), visible: :all)
  end

  it "offers copy and delete when the helper allows them" do
    allow(vc_test_controller).to receive(:can_copy_definition?).and_return(true)
    allow(vc_test_controller).to receive(:can_destroy_definition?).and_return(true)
    render_workspace(selected: academics.id)

    row = page.find("[data-flowchart-id='#{enrol.id}']")
    expect(row).to have_link(I18n.t("common.actions.copy"), href: "#{base}/#{enrol.id}/copy", visible: :all)
    expect(row).to have_link(I18n.t("common.actions.delete"), visible: :all)
  end

  it "renders in zh-CN" do
    render_workspace(selected: academics.id, locale: :"zh-CN")

    expect(page).to have_text(I18n.t("maint_core.flowcharts.index.new_flowchart", locale: :"zh-CN"))
    expect(page).to have_text(I18n.t("maint_core.nav.flowcharts", locale: :"zh-CN"))
  end
end
