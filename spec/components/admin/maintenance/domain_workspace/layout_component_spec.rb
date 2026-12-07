# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::DomainWorkspace::LayoutComponent, type: :component do
  let(:entries) do
    [
      Admin::Maintenance::DomainWorkspace::RailComponent::Entry.new(
        key: "11", title: "Academics", dot_class: "bg-blue-500", meta: "2 pages",
        count: 2, path: "/e?domain_id=11", active: true
      )
    ]
  end

  it "renders the empty-domains card outside a turbo-frame" do
    render_inline(described_class.new(
      workspace: "pages", frame_id: "page-domains", entries: [],
      new_domain_path: "/domains/new", domain_count: 0, no_domains: true,
      empty_title: "No domains yet", empty_description: "Create one first."
    )) { "workspace body" }

    expect(page).to have_css("[data-domain-workspace='pages']")
    empty = page.find("[data-role='no-domains']")
    expect(empty).to have_text("No domains yet")
    expect(empty).to have_text("Create one first.")
    expect(empty).to have_link(I18n.t("maint_core.entity_domains.index.new_domain"), href: "/domains/new")
    expect(page).not_to have_css("turbo-frame")
    expect(page).not_to have_text("workspace body")
  end

  it "wraps the rail and main column in a turbo-frame shell" do
    render_inline(described_class.new(
      workspace: "pages", frame_id: "page-domains", entries: entries,
      new_domain_path: "/domains/new", domain_count: 1, no_domains: false
    )) { "workspace body" }

    frame = page.find("turbo-frame#page-domains")
    expect(frame["data-turbo-action"]).to eq("advance")
    expect(frame).to have_text("workspace body")
    expect(frame).to have_css("[data-domain-key='11']", text: "Academics")
    expect(page).not_to have_css("[data-role='no-domains']")
  end

  it "renders in zh-CN" do
    I18n.with_locale(:"zh-CN") do
      render_inline(described_class.new(
        workspace: "pages", frame_id: "page-domains", entries: [],
        new_domain_path: "/domains/new", domain_count: 0, no_domains: true,
        empty_title: I18n.t("maint_core.entity_domains.workspace.no_domains_title"),
        empty_description: I18n.t("maint_core.domain_workspace.no_domains_description")
      ))
    end

    expect(page).to have_text(I18n.t("maint_core.entity_domains.workspace.no_domains_title", locale: :"zh-CN"))
    expect(page).to have_link(I18n.t("maint_core.entity_domains.index.new_domain", locale: :"zh-CN"))
  end
end
