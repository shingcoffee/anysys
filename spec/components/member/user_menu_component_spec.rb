# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::UserMenuComponent, type: :component do
  let_it_be(:customer) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer, first_name: "Lin", last_name: "Vega") }

  def item(key, label, icon, seg)
    Member::Navigation::Item.new(key: key, label: label, icon: icon, path: ->(c) { "/#{c.id}/member/#{seg}" },
                                 visible: ->(_) { true })
  end

  let(:items) { [item(:builtin_profile, "Profile", :user, "profile"), item(:builtin_security, "Security", :shield_check, "security")] }

  def render_menu(current_key: nil, **opts)
    render_inline(described_class.new(customer: customer, user: user, items: items, current_key: current_key, **opts))
  end

  it "shows the member's initials, name, and email on the trigger" do
    render_menu

    trigger = page.find("[data-component='member-user-menu'] button[data-user-menu-target='trigger']")
    expect(trigger).to have_text("LV")
    expect(trigger).to have_text(user.display_name)
    expect(trigger).to have_text(user.email)
    expect(trigger[:class]).to include("w-full")
    expect(trigger["aria-haspopup"]).to eq("menu")
    expect(trigger["aria-expanded"]).to eq("false")
    expect(trigger["data-action"]).to eq("click->user-menu#toggle")
  end

  it "opens the panel upward from the sidebar footer" do
    render_menu

    panel = page.find("div[role='menu']", visible: :all)
    expect(panel[:class]).to include("hidden", "bottom-full", "mb-2", "inset-x-0")
    expect(panel["aria-label"]).to eq("Account")
  end

  it "links to the account items and the sign-out destroy path" do
    render_menu

    expect(page).to have_link("Profile", href: "/#{customer.id}/member/profile", visible: :all)
    expect(page).to have_link("Security", href: "/#{customer.id}/member/security", visible: :all)
    expect(page).to have_css("a[data-turbo-method='delete'][href='/auth/sign_out']", text: "Sign out", visible: :all)
  end

  it "marks the current account page in the menu and on the trigger" do
    render_menu(current_key: :builtin_security)

    expect(page).to have_css("a[aria-current='page']", text: "Security", visible: :all)
    expect(page.find("button")[:class]).to include("bg-neutral-900/[0.05]")
  end

  it "leaves the trigger unmarked elsewhere" do
    render_menu(current_key: :builtin_home)

    expect(page).not_to have_css("a[aria-current]", visible: :all)
    expect(page.find("button")[:class]).not_to include("bg-neutral-900/[0.05]")
  end

  it "passes link data through to the account links" do
    render_menu(link_data: { action: "click->website-nav#close" })

    expect(page.find_link("Profile", visible: :all)["data-action"]).to eq("click->website-nav#close")
  end

  it "keeps only sign-out when there are no account items" do
    render_inline(described_class.new(customer: customer, user: user, items: []))

    expect(page).to have_css("a[role='menuitem']", count: 1, visible: :all)
    expect(page).not_to have_css("[role='separator']", visible: :all)
  end
end
