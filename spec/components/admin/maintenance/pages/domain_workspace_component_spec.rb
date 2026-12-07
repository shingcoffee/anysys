# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Pages::DomainWorkspaceComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:academics) { create(:entity_domain, customer: customer, name: "Academics", description: "Courses and students") }
  let(:commerce) { create(:entity_domain, customer: customer, name: "Commerce") }
  let!(:zebra) { create(:entity, customer: customer, name: "Zebra", display_label: "Zebra") }
  let!(:alpha) { create(:entity, customer: customer, name: "Alpha", display_label: "Alpha") }
  let!(:zebra_page) { create(:page, customer: customer, name: "Zebra form", description: "About zebras", entity: zebra) }
  let!(:alpha_page) { create(:page, :launched, customer: customer, name: "Alpha form", description: "About alphas", entity: alpha, audience_member: true) }
  let(:base) { "/#{customer.id}/admin/maintenance/pages" }

  before { allow(vc_test_controller).to receive(:current_user).and_return(double(platform_owner?: true)) }

  def page_item(record, processing: nil)
    EntityDomains::PageLayout::Item.new(page: record, processing: processing)
  end

  def sections_for(items_by_domain, processing_by_page: {})
    items_by_domain.map do |domain, pages|
      EntityDomains::Layout::Section.new(
        domain: domain,
        items: pages.map { |page| page_item(page, processing: processing_by_page[page]) }
      )
    end
  end

  def resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0)
    EntityDomains::ResourceCounts::Counts.new(entities:, pages:, flowcharts:, journeys:)
  end

  def default_tab_counts
    {
      academics.id.to_s => resource_counts(entities: 1, pages: 2, flowcharts: 3, journeys: 4),
      commerce.id.to_s => resource_counts(entities: 0, pages: 0, flowcharts: 0, journeys: 0),
      "ungrouped" => resource_counts(entities: 0, pages: 1, flowcharts: 0, journeys: 0)
    }
  end

  def render_workspace(selected: nil, query: nil, status: nil, extra_pages: {}, processing_by_page: {},
                       locale: :en, tab_counts: default_tab_counts)
    grouped = { academics => [zebra_page, alpha_page], commerce => [], nil => extra_pages.fetch(:ungrouped, []) }
              .merge(extra_pages.except(:ungrouped))
    sections = sections_for(grouped, processing_by_page: processing_by_page)
    I18n.with_locale(locale) do
      render_inline(described_class.new(sections: sections, customer_id: customer.id,
                                        selected: selected, query: query, status: status,
                                        tab_counts: tab_counts))
    end
  end

  def tab_count(key) = page.find("[data-role='domain-resource-tabs'] [data-tab='#{key}'] [data-role='tab-count']").text

  def page_ids = page.all("[data-role='domain-pages'] [data-page-id]").map { |row| row["data-page-id"].to_i }

  it "lists domains in the rail with page counts and a trailing ungrouped entry" do
    orphan = create(:page, customer: customer, name: "Loose")
    render_workspace(extra_pages: { ungrouped: [orphan] })

    expect(page).to have_css("[data-domain-workspace='pages']")
    rail = page.find("nav[aria-label='#{I18n.t("maint_core.entity_domains.index.navigator_label")}'] .card")
    expect(rail.all("[data-domain-key]").map { |link| link["data-domain-key"] })
      .to eq([academics.id.to_s, commerce.id.to_s, "ungrouped"])
    expect(rail.find("[data-domain-key='#{academics.id}']")).to have_text(I18n.t("maint_core.domain_workspace.stats.page_count", count: 2))
    expect(rail.find("[data-domain-key='#{academics.id}']")["aria-current"]).to eq("page")
  end

  it "groups the selected domain's pages by entity using EntityOrder" do
    render_workspace(selected: academics.id)

    groups = page.all("[data-role='entity-group']")
    expect(groups.map { |row| row["data-entity-id"] }).to eq([alpha.id.to_s, zebra.id.to_s])
    expect(groups.first).to have_link("Alpha", href: "/#{customer.id}/admin/maintenance/entities/#{alpha.id}")
    expect(page_ids).to eq([alpha_page.id, zebra_page.id])
  end

  it "shows audience, processing, status and the pages resource tab" do
    processing = EntityDomains::PageLayout::Processing.new(id: 7001, name: "Intake")
    render_workspace(selected: academics.id, processing_by_page: { alpha_page => processing })

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: "Academics")
    expect(header).to have_text("Courses and students")
    expect(header).to have_link(I18n.t("maint_core.pages.index.new_page"), href: "#{base}/new")
    actions = header.find("[data-role='domain-identity-actions']")
    expect(actions).to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(actions).to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))

    tabs = page.find("[data-role='domain-resource-tabs']")
    expect(tabs.find("[aria-current='page']")["data-tab"]).to eq("pages")
    expect(tabs.find("[data-tab='entities']")[:href]).to eq("/#{customer.id}/admin/maintenance/entities?domain_id=#{academics.id}")
    expect(tabs.find("[data-tab='flowcharts']")[:href]).to include("domain_id=#{academics.id}")
    expect(tab_count("entities")).to eq("1")
    expect(tab_count("pages")).to eq("2")
    expect(tab_count("flowcharts")).to eq("3")
    expect(tab_count("journeys")).to eq("4")
    expect(page).not_to have_css("nav[aria-label='#{I18n.t('maint_core.entity_domains.views.label')}']")

    row = page.find("[data-page-id='#{alpha_page.id}']")
    expect(row).to have_link("Alpha form", href: "#{base}/#{alpha_page.id}")
    expect(row).to have_text(I18n.t("common.visibility.admin"))
    expect(row).to have_text(I18n.t("common.visibility.member"))
    expect(row).to have_text(I18n.t("common.status.launched"))
    expect(row).to have_link("Intake", href: "/#{customer.id}/admin/maintenance/flowcharts/7001")
  end

  it "searches and filters by status, keeping the domain in every link" do
    render_workspace(selected: academics.id, query: "ZEBRA")
    expect(page_ids).to eq([zebra_page.id])
    expect(page.find("form[role='search']", visible: :all)).to have_css("input[name='domain_id'][value='#{academics.id}']", visible: :all)

    render_workspace(selected: academics.id, status: "launched")
    expect(page_ids).to eq([alpha_page.id])
    active = page.find("[role='group'] a[aria-current='true']")
    expect(active[:href]).to eq("#{base}?domain_id=#{academics.id}&status=launched")

    render_workspace(selected: academics.id, query: "nothing")
    expect(page).to have_text(I18n.t("maint_core.domain_workspace.pages.no_matches"))
    expect(page).to have_link(I18n.t("maint_core.entity_domains.index.clear_filters"), href: "#{base}?domain_id=#{academics.id}")
  end

  it "ignores an unknown status" do
    render_workspace(selected: academics.id, status: "bogus")

    expect(page_ids).to contain_exactly(zebra_page.id, alpha_page.id)
  end

  it "groups pages with no entity last and describes the ungrouped section" do
    orphan = create(:page, customer: customer, name: "Loose page")
    allow(orphan).to receive(:entity).and_return(nil)
    render_workspace(selected: "ungrouped", extra_pages: { ungrouped: [orphan] })

    header = page.find("[data-role='domain-header']")
    expect(header).to have_css("h2", text: I18n.t("maint_core.entity_domains.workspace.not_in_domain"))
    expect(header).to have_text(I18n.t("maint_core.domain_workspace.pages.not_in_domain_hint"))
    expect(header).to have_link(I18n.t("maint_core.pages.index.new_page"))
    expect(header).not_to have_css("[data-role='domain-identity-actions']")
    expect(header).not_to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(header).not_to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    expect(tab_count("pages")).to eq("1")
    expect(page.find("[data-role='entity-group']")).to have_text(I18n.t("maint_core.domain_workspace.pages.no_entity"))
    expect(page_ids).to eq([orphan.id])
  end

  it "em-dashes processing from the item, not page.flowchart" do
    chart = create(:flowchart, customer: customer, name: "Bound chart")
    zebra_page.update_columns(flowchart_id: chart.id)
    render_workspace(selected: academics.id)

    row = page.find("[data-page-id='#{zebra_page.id}']")
    expect(row).to have_text(I18n.t("common.labels.em_dash"))
    expect(row).not_to have_link("Bound chart")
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

  it "invites a first page in an empty domain" do
    render_workspace(selected: commerce.id)

    expect(page.find("[data-role='domain-pages']")).to have_text(I18n.t("maint_core.domain_workspace.pages.empty_domain"))
    expect(page).to have_link(I18n.t("maint_core.pages.index.new_page"), href: "#{base}/new")
  end

  it "hides copy and delete when the helper refuses them" do
    allow(vc_test_controller).to receive(:can_copy_definition?).and_return(false)
    allow(vc_test_controller).to receive(:can_destroy_definition?).and_return(false)
    render_workspace(selected: academics.id)

    row = page.find("[data-page-id='#{alpha_page.id}']")
    expect(row).to have_link(I18n.t("common.actions.edit"), href: "#{base}/#{alpha_page.id}/edit")
    expect(row).to have_link(I18n.t("maint_core.nav.versions"), visible: :all)
    expect(row).to have_link(I18n.t("maint_core.pages.preview"), visible: :all)
    expect(row).not_to have_link(I18n.t("common.actions.copy"), visible: :all)
    expect(row).not_to have_link(I18n.t("common.actions.delete"), visible: :all)
  end

  it "offers copy and delete when the helper allows them" do
    allow(vc_test_controller).to receive(:can_copy_definition?).and_return(true)
    allow(vc_test_controller).to receive(:can_destroy_definition?).and_return(true)
    render_workspace(selected: academics.id)

    row = page.find("[data-page-id='#{alpha_page.id}']")
    expect(row).to have_link(I18n.t("common.actions.copy"), href: "#{base}/#{alpha_page.id}/copy", visible: :all)
    expect(row).to have_link(I18n.t("common.actions.delete"), visible: :all)
  end

  it "renders in zh-CN" do
    render_workspace(selected: academics.id, locale: :"zh-CN")

    expect(page).to have_text(I18n.t("maint_core.pages.index.new_page", locale: :"zh-CN"))
    expect(page).to have_text(I18n.t("maint_core.nav.pages", locale: :"zh-CN"))
  end
end
