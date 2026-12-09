# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::SidebarComponent, type: :component do
  let_it_be(:customer) { create(:customer, name: "Acme") }
  let_it_be(:user) { create(:user, :member, customer: customer, first_name: "Lin", last_name: "Vega") }

  def section(key, label, items) = Member::Navigation::Sections::Section.new(key: key, label: label, items: items)

  def item(key, label, icon, seg)
    Member::Navigation::Item.new(
      key: key, label: label, icon: icon,
      path: ->(c) { seg.empty? ? "/#{c.id}/member" : "/#{c.id}/member/#{seg}" },
      visible: ->(_) { true }
    )
  end

  let(:sections) do
    [section(:lead, nil,
             [item(:builtin_home, "Home", :home, ""), item(:payments, "Payments", :credit_card, "payments")]),
     section(:domain_5, "Academics",
             [item(:journey_3, "Enrol on a course", :document_text, "pages/3"),
              item(:entity_9, "Orders", :unknown_icon, "entity_9")])]
  end
  let(:account_items) { [item(:builtin_profile, "Profile", :user, "profile")] }

  def render_sidebar(current_key: :payments, sections: self.sections, account_items: self.account_items, **opts)
    render_inline(described_class.new(customer: customer, user: user, sections: sections, account_items: account_items,
                                      current_key: current_key, **opts))
  end

  it "keeps the icon catalog the member surface settings form offers" do
    expect(described_class::ICON_PATHS.keys).to include(:home, :user, :shield_check, :credit_card, :document_text, :rectangle_stack)
  end

  it "renders the brand mark and links the customer name and portal label home" do
    render_sidebar

    brand = page.find_link(href: "/#{customer.id}/member", text: "Acme")
    expect(brand).to have_text("Member portal")
    expect(brand).to have_css("[data-brand-mark] svg", visible: :all)
  end

  it "leads with an unlabelled list, then a labelled list per domain section" do
    render_sidebar

    lead = page.find("[data-sidebar-section='lead']")
    expect(lead).not_to have_css("p")
    expect(lead.find("ul")["aria-label"]).to eq("Menu")
    expect(lead).to have_link("Payments", href: "/#{customer.id}/member/payments")

    domain = page.find("[data-sidebar-section='domain_5']")
    label = domain.find("p", text: "Academics")
    expect(label[:id]).to eq("member-desktop-domain_5")
    expect(domain.find("ul")["aria-labelledby"]).to eq(label[:id])
    expect(domain.all("li a").map(&:text).map(&:strip)).to eq(["Enrol on a course", "Orders"])
    expect(page.all("[data-sidebar-section]").map { |el| el["data-sidebar-section"] }).to eq(%w[lead domain_5])
  end

  it "keys section label ids apart in the drawer" do
    render_sidebar(drawer: true)

    expect(page).to have_css("p#member-drawer-domain_5", text: "Academics")
  end

  it "gives every entry its icon" do
    render_sidebar

    expect(page.find_link("Orders")).to have_css("svg")
    expect(page.find_link("Enrol on a course").find("svg path")["d"]).to eq(described_class::ICON_PATHS[:document_text])
  end

  it "pins the account switcher to the footer and keeps account pages out of the menu" do
    render_sidebar

    footer = page.find("[data-sidebar-group='account']")
    expect(footer[:class]).to include("shrink-0", "border-t")
    expect(footer).to have_css("[data-component='member-user-menu']")
    expect(footer).to have_text(user.display_name)
    expect(footer).to have_link("Profile", href: "/#{customer.id}/member/profile", visible: :all)
    expect(page.find("nav")).not_to have_link("Profile")
  end

  it "scrolls the menu in a pane that reveals the current item" do
    render_sidebar

    pane = page.find("nav[data-controller='sidebar-scroll']")
    expect(pane[:class]).to include("overflow-y-auto")
    expect(pane["data-sidebar-scroll-key-value"]).to eq("member-desktop")
    expect(pane["data-sidebar-scroll-reveal-value"]).to eq("true")
  end

  it "keys the drawer's scroll position apart from the desktop sidebar" do
    render_sidebar(drawer: true)

    expect(page.find("[data-controller='sidebar-scroll']")["data-sidebar-scroll-key-value"]).to eq("member-drawer")
  end

  describe "menu search" do
    let(:sections) do
      [section(:lead, nil, [item(:builtin_home, "Home", :home, "")]),
       section(:domain_5, "Academics",
               Array.new(described_class::FILTER_THRESHOLD - 1) { |i|
                 item(:"entity_#{i}", "Thing #{i}", :rectangle_stack, "entity_#{i}")
               })]
    end

    it "adds a list-filter search box over every section once the menu is long" do
      render_sidebar(current_key: nil)

      nav = page.find("nav[data-controller='sidebar-scroll list-filter']")
      input = nav.find("input[type='search'][data-list-filter-target='search']")
      expect(input["data-action"]).to eq("input->list-filter#search")
      expect(input["aria-label"]).to eq("Search menu")
      expect(nav).to have_css("[data-sidebar-section='lead'][data-list-filter-target='group']")
      expect(nav).to have_css("li[data-list-filter-target='item'][data-search-text='Home']")
      expect(nav).to have_css("li[data-list-filter-target='item'][data-search-text='Thing 0 Academics']")
      expect(nav).to have_css("p.hidden[data-list-filter-target='empty']", text: "No matching items", visible: :all)
    end
  end

  it "skips the search box for a short menu" do
    render_sidebar

    expect(page).not_to have_css("input[type='search']")
    expect(page).not_to have_css("[data-list-filter-target='empty']", visible: :all)
    expect(page.find("nav")["data-controller"]).to eq("sidebar-scroll")
  end

  it "marks only the current item, with the accent rail" do
    render_sidebar

    current = page.find("nav a[aria-current='page']")
    expect(current).to have_text("Payments")
    expect(page).to have_css("nav a[aria-current='page']", count: 1)
    expect(current).to have_css("span.absolute[aria-hidden='true']")
    expect(current.find("svg")[:class]).to include("text-member-accent")
    expect(page.find_link("Home")).not_to have_css("span.absolute")
  end

  it "marks a current entry inside a domain section" do
    render_sidebar(current_key: :entity_9)

    expect(page.find("[data-sidebar-section='domain_5']").find_link("Orders")["aria-current"]).to eq("page")
  end

  it "falls back to the records glyph for an unknown icon" do
    render_sidebar(current_key: nil)

    expect(page.find_link("Orders").find("svg path")["d"]).to eq(described_class::ICON_PATHS[:rectangle_stack])
  end

  it "adds the close button and closes the drawer on navigation in drawer mode" do
    render_sidebar(drawer: true)

    expect(page).to have_css("button[data-action='click->website-nav#close']")
    expect(page.find_link("Payments")["data-action"]).to eq("click->website-nav#close")
    expect(page.find_link("Profile", visible: :all)["data-action"]).to eq("click->website-nav#close")
  end

  it "leaves links untouched outside the drawer" do
    render_sidebar

    expect(page).not_to have_css("button[data-action='click->website-nav#close']")
    expect(page.find_link("Payments")["data-action"]).to be_nil
  end
end
