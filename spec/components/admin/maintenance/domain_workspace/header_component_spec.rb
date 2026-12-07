# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::DomainWorkspace::HeaderComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:counts) { EntityDomains::ResourceCounts::Counts.new(entities: 1, pages: 2, flowcharts: 3, journeys: 4) }

  def render_header(current_tab: :pages, ungrouped: false, owner: true, domain: nil, counts: self.counts)
    allow(vc_test_controller).to receive(:current_user).and_return(double(platform_owner?: owner))
    render_inline(described_class.new(
      customer_id: customer.id, domain_key: ungrouped ? "ungrouped" : (domain&.id || 42).to_s,
      title: ungrouped ? "Not in a domain" : "Academics",
      description: ungrouped ? "Hint" : "Courses",
      stats: ungrouped ? [] : ["3 pages"],
      current_tab: current_tab, ungrouped: ungrouped, domain: domain, counts: counts
    ))
  end

  def tab_count(key) = page.find("[data-role='domain-resource-tabs'] [data-tab='#{key}'] [data-role='tab-count']").text

  it "keeps domain_id on every resource tab and marks the current one" do
    render_header(current_tab: :pages)

    nav = page.find("[data-role='domain-resource-tabs']")
    expect(nav["aria-label"]).to eq(I18n.t("maint_core.domain_workspace.tabs.label"))
    expect(nav.find("[data-tab='pages']")["aria-current"]).to eq("page")
    expect(nav.find("[data-tab='entities']")[:href]).to eq("/#{customer.id}/admin/maintenance/entities?domain_id=42")
    expect(nav.find("[data-tab='pages']")[:href]).to eq("/#{customer.id}/admin/maintenance/pages?domain_id=42")
    expect(nav.find("[data-tab='flowcharts']")[:href]).to eq("/#{customer.id}/admin/maintenance/flowcharts?domain_id=42")
    expect(nav.find("[data-tab='journeys']")[:href]).to eq("/#{customer.id}/admin/maintenance/journeys?domain_id=42")
    expect(nav.find("[data-tab='flowcharts']")["data-turbo-frame"]).to eq("_top")
    expect(tab_count("entities")).to eq("1")
    expect(tab_count("pages")).to eq("2")
    expect(tab_count("flowcharts")).to eq("3")
    expect(tab_count("journeys")).to eq("4")
  end

  it "places compact edit and delete controls after a real domain name" do
    domain = create(:entity_domain, customer: customer, name: "Academics")
    render_header(domain: domain)

    actions = page.find("[data-role='domain-identity-actions']")
    edit = actions.find_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(edit[:href]).to eq("/#{customer.id}/admin/maintenance/entity_domains/#{domain.id}/edit")
    expect(edit["data-turbo-frame"]).to eq("_top")
    expect(edit["title"]).to eq(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(actions).to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
  end

  it "omits the Flowcharts and Journeys tabs when the viewer cannot see them" do
    render_header(owner: false)

    expect(page).not_to have_css("[data-tab='flowcharts']")
    expect(page).not_to have_css("[data-tab='journeys']")
    expect(page).to have_css("[data-tab='entities']")
    expect(page).to have_css("[data-tab='pages']")
  end

  it "uses the warning tile for the ungrouped section and still shows counts" do
    render_header(ungrouped: true, counts: EntityDomains::ResourceCounts::Counts.new(
      entities: 0, pages: 1, flowcharts: 0, journeys: 2
    ))

    expect(page).to have_css("h2", text: "Not in a domain")
    expect(page).to have_text("Hint")
    expect(page).not_to have_css("[data-role='domain-identity-actions']")
    expect(page).not_to have_link(I18n.t("maint_core.entity_domains.index.edit_domain"))
    expect(page).not_to have_button(I18n.t("maint_core.entity_domains.index.delete_domain"))
    expect(page.find("[data-tab='pages']")[:href]).to include("domain_id=ungrouped")
    expect(tab_count("pages")).to eq("1")
    expect(tab_count("journeys")).to eq("2")
  end

  it "renders in zh-CN" do
    allow(vc_test_controller).to receive(:current_user).and_return(double(platform_owner?: true))
    I18n.with_locale(:"zh-CN") do
      render_inline(described_class.new(
        customer_id: customer.id, domain_key: "42", title: "Academics",
        description: "Courses", stats: [], current_tab: :entities, counts: counts
      ))
    end

    expect(page).to have_text(I18n.t("maint_core.nav.entities", locale: :"zh-CN"))
    expect(page).to have_text(I18n.t("maint_core.nav.pages", locale: :"zh-CN"))
    expect(page).to have_text(I18n.t("maint_core.nav.journeys", locale: :"zh-CN"))
  end
end
