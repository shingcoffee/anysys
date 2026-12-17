# frozen_string_literal: true

require "rails_helper"

RSpec.describe MenuBarComponent, type: :component do
  let(:customer) { build_stubbed(:customer, id: 12345678) }
  let(:items) { MenuRegistry.for(double(owner?: false, admin_or_owner?: false)) }

  it "renders one link per visible item" do
    render_inline described_class.new(customer: customer, items: items, current_menu_item: :home)
    expect(page).to have_link("Home", href: "/12345678/admin/dashboard")
    expect(page).to have_link("AI Assistant", href: "/12345678/admin/assistant")
    expect(page).to have_link("Domains", href: "/12345678/admin/domains")
    expect(page).not_to have_css("[data-menu-item-key='pages']")
    expect(page).not_to have_text("Content")
    expect(page).not_to have_link("Website")
    expect(page).not_to have_link("Modules")
    expect(page).to have_link("Settings")
    expect(page).not_to have_css("[data-menu-item-key='maintenance']")
  end

  it "marks the current item active via aria-current" do
    render_inline described_class.new(customer: customer, items: items, current_menu_item: :entities)
    active = page.find("a", text: "Domains")
    expect(active["aria-current"]).to eq("page")
    expect(active).to have_css("svg[aria-hidden='true']")
    expect(active[:class]).to include("after:bg-accent")
    expect(active.find("span")[:class]).to include("text-text-primary")

    idle = page.find("a", text: "Home")
    expect(idle[:class]).not_to include("after:bg-accent")
    expect(idle.find("span")[:class]).to include("text-text-secondary")
  end

  it "keeps the owner-only Maintenance link visible beside Settings outside the scrolling destinations" do
    owner_items = MenuRegistry.for(double(admin_or_owner?: true, platform_owner?: true))
    render_inline described_class.new(customer: customer, items: owner_items, current_menu_item: :maintenance)

    utility = page.find("nav [data-menu-bar-utility]")
    expect(utility).to have_link("Settings")
    expect(utility).to have_link("Maintenance", href: "/12345678/admin/maintenance")
    expect(utility).to have_css("a[data-menu-item-key='maintenance'][aria-current='page']")
  end

  it "shows utility items as icons at every width, keeping the label for screen readers and a hover tooltip" do
    render_inline described_class.new(customer: customer, items: items, current_menu_item: :home)

    settings = page.find("[data-menu-bar-utility] a[data-menu-item-key='settings']")
    expect(settings["title"]).to be_nil
    expect(settings).to have_css("span.sr-only", text: "Settings")
    expect(settings).not_to have_css(".xl\\:not-sr-only")
    expect(settings).to have_css("span[aria-hidden='true'].group-hover\\/tab\\:opacity-100", text: "Settings")
    expect(settings).not_to have_css("span[aria-hidden='true'].xl\\:hidden")
  end

  it "keeps the menu on one row by mirroring every destination into a hidden More menu" do
    enabled_customer = create(:customer)
    %w[authentication email sms].each { |key| enable_module!(key, enabled_customer) }
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)

    render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :entities)

    strip = page.find("nav[data-menu-bar] [data-controller='menu-overflow']")
    expect(strip.all("[data-menu-overflow-target='item']").size).to eq(5)
    more = strip.find("details[data-menu-bar-more][hidden]", visible: :all)
    expect(more["data-menu-overflow-target"]).to eq("more")
    expect(more["data-controller"]).to eq("menu-placement")
    expect(more["data-menu-placement-align-value"]).to eq("start")
    expect(more).to have_css("summary", text: "More", visible: :all)

    entries = more.all("[data-menu-overflow-target='overflowItem'][hidden]", visible: :all)
    expect(entries.map { |entry| entry.text(:all).squish })
      .to eq(["Home", "AI Assistant", "Users", "Communication Email Send emails and track delivery SMS Run text message campaigns", "Domains"])
    expect(entries.last).to have_css("a[aria-current='page'][href='/#{enabled_customer.id}/admin/domains']", visible: :all)
    expect(entries.first).not_to have_css("a[aria-current]", visible: :all)
    expect(more).not_to have_css("[data-menu-item-key]", visible: :all)

    I18n.with_locale(:"zh-CN") do
      render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :home)
      expect(page).to have_css("details[data-menu-bar-more] summary", text: "更多", visible: :all)
    end
  end

  it "opens dropdowns under their own label" do
    enabled_customer = create(:customer)
    enable_module!("email", enabled_customer)
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)

    render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :home)

    communication = page.find("details[data-menu-item-key='communication']")
    expect(communication["data-menu-placement-align-value"]).to eq("start")
    expect(communication).to have_css("[data-menu-placement-target='panel'].left-0", visible: :all)
  end

  it "describes each dropdown destination with an icon tile and translated summary" do
    enabled_customer = create(:customer)
    enable_module!("email", enabled_customer)
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)
    render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :home)

    email = page.find("details[data-menu-item-key='communication'] a", text: "Email", visible: :all)
    expect(email).to have_css("svg[aria-hidden='true']", visible: :all)
    expect(email).to have_text(:all, "Send emails and track delivery")

    I18n.with_locale(:"zh-CN") do
      render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :home)
      expect(page).to have_css("details[data-menu-item-key='communication'] a", text: "发送邮件，跟踪投递状态", visible: :all)
    end
  end

  it "does not render when there are zero items" do
    render_inline described_class.new(customer: customer, items: [], current_menu_item: :home)
    expect(page).not_to have_selector("nav")
  end

  it "renders the ordered tenant shortcuts and an accessible Communication disclosure" do
    enabled_customer = create(:customer)
    %w[authentication payment email sms].each { |key| enable_module!(key, enabled_customer) }
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)

    render_inline described_class.new(customer: enabled_customer, items: visible_items,
                                      current_menu_item: :home)

    nav = page.find("nav[aria-label='Dashboard menu']")
    expect(nav.all("a[data-menu-item-key], details[data-menu-item-key]").first(5).map { |element|
      element["data-menu-item-key"]
    }).to eq(%w[home assistant users payments communication])
    expect(nav).to have_link("Users", href: "/#{enabled_customer.id}/admin/modules/authentication/users")
    expect(nav).to have_link("Payments", href: "/#{enabled_customer.id}/admin/modules/payments/transactions")
    expect(nav).to have_css("details summary", text: "Communication")
    expect(nav).to have_css("details a[href='/#{enabled_customer.id}/admin/modules/emails/send_activities']", text: "Email", visible: :all)
    expect(nav).to have_css("details a[href='/#{enabled_customer.id}/admin/modules/sms/campaigns']", text: "SMS", visible: :all)
  end

  it "highlights the direct destination on nested module pages" do
    enabled_customer = create(:customer)
    %w[authentication payment email].each { |key| enable_module!(key, enabled_customer) }
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)

    render_inline described_class.new(customer: enabled_customer, items: visible_items,
                                      current_menu_item: :communication,
                                      current_path: "/#{enabled_customer.id}/admin/modules/emails/send_activities/new")

    expect(page).to have_css("details[data-menu-item-key='communication'] summary[aria-current='page']")
    expect(page).to have_css("details[data-menu-item-key='communication'] a[aria-current='page']", text: "Email", visible: :all)

    render_inline described_class.new(customer: enabled_customer, items: visible_items, current_menu_item: :users,
                                      current_path: "/#{enabled_customer.id}/admin/modules/authentication/events")

    expect(page).to have_css("a[data-menu-item-key='users'][aria-current='page']")
  end

  it "highlights Website on module list and editor routes" do
    enabled_customer = create(:customer)
    enable_module!("website", enabled_customer)
    visible_items = MenuRegistry.for(double(admin_or_owner?: true), customer: enabled_customer)

    ["/#{enabled_customer.id}/admin/modules/website", "/#{enabled_customer.id}/admin/modules/website/pages/new"].each do |path|
      render_inline described_class.new(customer: enabled_customer, items: visible_items,
                                        current_menu_item: :website_pages, current_path: path)

      expect(page).to have_css("a[data-menu-item-key='website_pages'][href='/#{enabled_customer.id}/admin/modules/website'][aria-current='page']",
                               text: "Website")
    end
  end

  it "highlights Domains on a form's publishing panel" do
    render_inline described_class.new(customer: customer, items: items, current_menu_item: :entities,
                                      current_path: "/12345678/admin/pages/1")

    expect(page).to have_css("a[data-menu-item-key='entities'][aria-current='page']", text: "Domains")
  end
end
