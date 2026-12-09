# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::ShellComponent, type: :component do
  let_it_be(:customer) { create(:customer) }
  let(:user)     { create(:user, :member, customer: customer) }

  def render_shell(path: "/#{customer.id}/member", **opts, &block)
    block ||= proc { "page body" }
    with_request_url(path) do
      render_inline(described_class.new(customer: customer, user: user, **opts), &block)
    end
  end

  it "renders the sidebar, the sticky top bar, and the wrapped content" do
    render_shell

    expect(page).to have_css("[data-shell='member']")
    expect(page).to have_css("aside [data-component='member-sidebar']")
    expect(page).to have_css("header.sticky")
    expect(page).to have_css("main#member-main", text: "page body")
  end

  it "offers a skip link to the main content" do
    render_shell

    expect(page).to have_link("Skip to content", href: "#member-main")
  end

  it "keeps the desktop sidebar out of the small-screen layout" do
    render_shell

    expect(page.find("aside")[:class]).to include("hidden", "lg:block", "w-64")
  end

  it "wires the nav controller and closes it before Turbo caches the page" do
    render_shell

    root = page.find("[data-controller='website-nav']")
    expect(root["data-action"]).to include("turbo:before-cache@window->website-nav#close")
  end

  it "renders the drawer as a left-side dialog holding the sidebar" do
    render_shell

    panel = page.find("#member-nav-panel", visible: :all)
    expect(panel["role"]).to eq("dialog")
    expect(panel["data-website-nav-target"]).to eq("panel")
    expect(panel[:class]).to include("hidden", "left-0", "lg:hidden")
    expect(panel).to have_css("[data-component='member-sidebar'] button[data-action='click->website-nav#close']", visible: :all)
  end

  it "renders a drawer backdrop that closes the menu on click" do
    render_shell

    scrim = page.find("[data-website-nav-target='backdrop']", visible: :all)
    expect(scrim["data-action"]).to eq("click->website-nav#close")
    expect(scrim["aria-hidden"]).to eq("true")
    expect(scrim[:class]).to include("hidden", "lg:hidden")
  end

  it "renders an accessible menu button for the drawer" do
    render_shell

    button = page.find("button[data-website-nav-target='trigger']")
    expect(button["data-action"]).to eq("click->website-nav#toggle")
    expect(button["aria-expanded"]).to eq("false")
    expect(button["aria-controls"]).to eq("member-nav-panel")
    expect(button["aria-label"]).to eq("Open navigation")
    expect(button[:class]).to include("lg:hidden")
  end

  it "links the customer name to the portal home" do
    render_shell

    expect(page).to have_link(customer.name, href: "/#{customer.id}/member")
  end

  it "uses the translucent top bar on the neutral canvas" do
    render_shell

    expect(page.find("header")[:class]).to include("bg-neutral-50/80", "backdrop-blur-xl")
    expect(page.find("[data-shell='member']")[:class]).to include("bg-neutral-50")
  end

  it "applies the default measure when none given" do
    render_shell

    expect(page).to have_css("main.max-w-6xl")
  end

  it "applies the narrow container width" do
    render_shell(container_width: :narrow)

    expect(page).to have_css("main.max-w-3xl")
  end

  it "renders content edge-to-edge when container_width is :edge" do
    render_shell(container_width: :edge)

    expect(page).not_to have_css("main.max-w-6xl")
    expect(page).to have_css("main.w-full")
  end

  it "raises on an unknown container width" do
    expect {
      described_class.new(customer: customer, user: user, container_width: :bogus)
    }.to raise_error(ArgumentError, /Unknown container_width/)
  end

  it "uses rounded-xl on flash banners" do
    allow_any_instance_of(ActionDispatch::Flash::FlashHash).to receive(:any?).and_return(true)
    allow_any_instance_of(ActionDispatch::Flash::FlashHash).to receive(:each).and_yield("notice", "All good!")
    render_shell { "x" }

    expect(page).to have_css("div.rounded-xl", text: "All good!")
  end

  it "keeps the account switcher in the sidebar footer, not the top bar" do
    render_shell

    expect(page.find("header")).not_to have_css("[data-component='member-user-menu']")
    expect(page).to have_css("aside [data-sidebar-group='account'] [data-component='member-user-menu']")
  end

  it "shows the current section after a link home in the breadcrumb" do
    render_shell(path: "/#{customer.id}/member/security")

    crumbs = page.find("header nav[aria-label='Breadcrumb']")
    expect(crumbs).to have_link("Home", href: "/#{customer.id}/member")
    expect(crumbs).to have_css("[aria-current='page']", text: "Security")
  end

  it "names the domain section between home and the current entry" do
    entity = create(:entity, customer: customer, name: "Enrolment",
                             property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
    domain = create(:entity_domain, customer: customer, name: "Academics")
    EntityDomainMembership.create!(customer: customer, entity_domain: domain, entity: entity)
    Member::SurfaceSetting.create!(customer: customer, surface_key: "entity_#{entity.id}", source_key: "entities", enabled: true)

    render_shell(path: "/#{customer.id}/member/entity_#{entity.id}")

    crumbs = page.find("header nav[aria-label='Breadcrumb']")
    expect(crumbs.all("li").map { |li| li.text.strip }).to eq(%w[Home Academics Enrolment])
    expect(crumbs).not_to have_link("Academics")
    expect(page.find("aside [data-sidebar-section='domain_#{domain.id}']")).to have_link("Enrolment")
  end

  it "skips the section crumb for an entry outside a domain" do
    render_shell(path: "/#{customer.id}/member/security")

    expect(page).not_to have_css("[data-breadcrumb='section']")
  end

  it "shows only the current section on the portal home" do
    render_shell

    crumbs = page.find("header nav[aria-label='Breadcrumb']")
    expect(crumbs).not_to have_link("Home")
    expect(crumbs).to have_css("[aria-current='page']", text: "Home")
  end

  it "omits the breadcrumb on a page outside the navigation" do
    render_shell(path: "/#{customer.id}/member/pages/7")

    expect(page).not_to have_css("nav[aria-label='Breadcrumb']")
  end
end
