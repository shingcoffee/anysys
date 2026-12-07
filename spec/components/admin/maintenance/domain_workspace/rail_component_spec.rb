# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::DomainWorkspace::RailComponent, type: :component do
  let(:entries) do
    [
      { key: "11", title: "Academics", dot_class: "bg-blue-500", meta: "2 pages", count: 2, path: "/e?domain_id=11", active: true },
      { key: "22", title: "Commerce", dot_class: "bg-green-500", meta: "0 pages", count: 0, path: "/e?domain_id=22", active: false },
      { key: "ungrouped", title: "Not in a domain", dot_class: "bg-warning", meta: "1 page", count: 1, path: "/e?domain_id=ungrouped", active: false }
    ].map { |attrs| described_class::Entry.new(**attrs) }
  end

  def render_rail
    render_inline(described_class.new(entries: entries, new_domain_path: "/domains/new", domain_count: 2))
  end

  it "lists domains in order with keys, the active page, and a new-domain link" do
    render_rail

    rail = page.find("nav[aria-label='#{I18n.t("maint_core.entity_domains.index.navigator_label")}'] .card")
    expect(rail.all("[data-domain-key]").map { |link| link["data-domain-key"] }).to eq(%w[11 22 ungrouped])
    active = rail.find("[data-domain-key='11']")
    expect(active["aria-current"]).to eq("page")
    expect(active).to have_text("Academics")
    expect(active).to have_text("2 pages")
    expect(rail.find("[data-domain-key='ungrouped']")).to have_text("Not in a domain")
    expect(rail).to have_link(I18n.t("maint_core.entity_domains.index.new_domain"), href: "/domains/new")
    expect(page).to have_css("ul.lg\\:hidden a[data-domain-key='22']", text: "Commerce")
  end

  it "renders in zh-CN" do
    I18n.with_locale(:"zh-CN") { render_rail }

    expect(page).to have_text(I18n.t("maint_core.entity_domains.index.domains_heading", locale: :"zh-CN"))
  end
end
