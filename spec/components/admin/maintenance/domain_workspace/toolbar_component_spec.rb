# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::DomainWorkspace::ToolbarComponent, type: :component do
  let(:filters) do
    [
      { label: "All", path: "/pages?domain_id=42", active: false },
      { label: "Launched", path: "/pages?domain_id=42&status=launched", active: true }
    ]
  end

  def render_toolbar(query: "alpha", hidden: { domain_id: "42", status: "launched", kind: "bridge" }, **overrides)
    render_inline(described_class.new(
      title: "Pages", count: 3, heading_id: "domain-pages-title", search_id: "page-domains-search",
      search_label: "Search pages in Academics", search_placeholder: "Search pages…",
      query: query, hidden: hidden, form_action: "/pages?domain_id=42",
      filters: filters, filter_aria: "Status", **overrides
    ))
  end

  it "keeps hidden domain_id, status and kind fields" do
    render_toolbar

    form = page.find("form[role='search']", visible: :all)
    expect(form["action"]).to eq("/pages?domain_id=42")
    expect(form).to have_css("input[type='hidden'][name='domain_id'][value='42']", visible: :all)
    expect(form).to have_css("input[type='hidden'][name='status'][value='launched']", visible: :all)
    expect(form).to have_css("input[type='hidden'][name='kind'][value='bridge']", visible: :all)
    expect(page.find("h3#domain-pages-title")).to have_text("Pages")
    expect(page.find("[role='group']")["aria-label"]).to eq("Status")
  end

  it "escapes the query value" do
    hostile = '"><img src=x onerror=alert(1)>'
    render_toolbar(query: hostile)

    expect(page).not_to have_css("img")
    expect(page.find("input[type='search']")["value"]).to eq(hostile)
  end

  it "omits blank hidden fields" do
    render_toolbar(hidden: { domain_id: "42", status: nil, kind: nil })

    form = page.find("form[role='search']", visible: :all)
    expect(form).to have_css("input[type='hidden'][name='domain_id'][value='42']", visible: :all)
    expect(form).not_to have_css("input[type='hidden'][name='status']", visible: :all)
    expect(form).not_to have_css("input[type='hidden'][name='kind']", visible: :all)
  end

  it "renders in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_inline(described_class.new(
        title: I18n.t("maint_core.nav.pages"), count: 1, heading_id: "domain-pages-title",
        search_id: "page-domains-search",
        search_label: I18n.t("maint_core.domain_workspace.pages.search_label", name: "Academics"),
        search_placeholder: I18n.t("maint_core.pages.index.search_placeholder"),
        query: "", hidden: { domain_id: "42" }, form_action: "/pages",
        filters: [{ label: I18n.t("common.status.launched"), path: "/pages?status=launched", active: true }],
        filter_aria: I18n.t("common.labels.status")
      ))
    end

    expect(page).to have_text(I18n.t("maint_core.nav.pages", locale: :"zh-CN"))
    expect(page.find("[role='group']")["aria-label"]).to eq(I18n.t("common.labels.status", locale: :"zh-CN"))
  end
end
