# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::SidebarComponent, type: :component do
  let_it_be(:customer) { create(:customer, name: "Acme") }
  let_it_be(:user) { create(:user, :member, customer: customer, first_name: "Lin", last_name: "Vega") }

  def item(key, label, icon, seg, group: :menu)
    Member::Navigation::Item.new(
      key: key, label: label, icon: icon, group: group,
      path: ->(c) { seg.empty? ? "/#{c.id}/member" : "/#{c.id}/member/#{seg}" },
      visible: ->(_) { true }
    )
  end

  let(:items) do
    [item(:builtin_home, "Home", :home, ""), item(:payments, "Payments", :credit_card, "payments"),
     item(:entity_9, "Orders", :unknown_icon, "entity_9", group: :records)]
  end
  let(:account_items) { [item(:builtin_profile, "Profile", :user, "profile")] }

  def render_sidebar(current_key: :payments, items: self.items, account_items: self.account_items, **opts)
    render_inline(described_class.new(customer: customer, user: user, items: items, account_items: account_items,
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

  it "nests records under the menu and pins the account switcher to the footer" do
    render_sidebar

    menu = page.find("ul[data-sidebar-group='menu']")
    expect(menu).to have_link("Payments", href: "/#{customer.id}/member/payments")
    expect(menu.find("li[data-sidebar-group='records']")).to have_link("Orders", href: "/#{customer.id}/member/entity_9")

    footer = page.find("[data-sidebar-group='account']")
    expect(footer[:class]).to include("shrink-0", "border-t")
    expect(footer).to have_css("[data-component='member-user-menu']")
    expect(footer).to have_text(user.display_name)
    expect(footer).to have_link("Profile", href: "/#{customer.id}/member/profile", visible: :all)
  end

  it "keeps the account pages out of the main menu" do
    render_sidebar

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

  it "groups records in an open disclosure labelled with their count" do
    render_sidebar

    details = page.find("li[data-sidebar-group='records'] details[open]")
    summary = details.find("summary")
    expect(summary).to have_text("Records")
    expect(summary).to have_css("span", exact_text: "1")
  end

  it "renders records as text-only nested links" do
    render_sidebar

    link = page.find("li[data-sidebar-group='records']").find_link("Orders")
    expect(link).not_to have_css("svg")
    expect(link[:class]).to include("h-8")
  end

  describe "records filter" do
    let(:items) do
      Array.new(described_class::FILTER_THRESHOLD) { |i| item(:"entity_#{i}", "Thing #{i}", :rectangle_stack, "entity_#{i}", group: :records) }
    end

    it "adds a list-filter search box once the records list is long" do
      render_sidebar(current_key: nil)

      records = page.find("[data-sidebar-group='records'][data-controller='list-filter']")
      input = records.find("input[type='search'][data-list-filter-target='search']")
      expect(input["data-action"]).to eq("input->list-filter#search")
      expect(input["aria-label"]).to eq("Filter records")
      expect(records).to have_css("li[data-list-filter-target='item'][data-search-text='Thing 0']")
      expect(records).to have_css("p.hidden[data-list-filter-target='empty']", text: "No matching records", visible: :all)
    end
  end

  it "skips the filter box for a short records list" do
    render_sidebar

    expect(page).not_to have_css("input[type='search']")
  end

  it "omits the records group when no records surfaces are visible" do
    render_sidebar(items: items.reject(&:records?), current_key: nil)

    expect(page).not_to have_css("[data-sidebar-group='records']")
  end

  it "marks only the current item, with the accent rail" do
    render_sidebar

    current = page.find("nav a[aria-current='page']")
    expect(current).to have_text("Payments")
    expect(page).to have_css("nav a[aria-current='page']", count: 1)
    expect(current).to have_css("span.absolute[aria-hidden='true']")
    expect(page.find_link("Home")).not_to have_css("span.absolute")
  end

  it "highlights the records icon while a record page is current" do
    render_sidebar(current_key: :entity_9)

    expect(page.find("summary svg", match: :first)[:class]).to include("text-member-accent")
    expect(page.find_link("Orders")["aria-current"]).to eq("page")
  end

  it "falls back to the records glyph for an unknown icon" do
    render_sidebar(items: [item(:x, "Misc", :unknown_icon, "x")], account_items: [], current_key: nil)

    expect(page.find_link("Misc").find("svg path")["d"]).to eq(described_class::ICON_PATHS[:rectangle_stack])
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
