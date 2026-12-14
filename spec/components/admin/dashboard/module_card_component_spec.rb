# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Dashboard::ModuleCardComponent, type: :component do
  def render_card(**overrides)
    render_inline(
      described_class.new(
        **{
          key: "authentication",
          name: "User Authentication",
          description: "Manage users and sign-in for this organization.",
          primary: OpenStruct.new(label: "Users", href: "/users"),
          secondaries: [
            OpenStruct.new(label: "Security Log", href: "/events"),
            OpenStruct.new(label: "Sign up", href: "/sign-up")
          ]
        }.merge(overrides)
      )
    )
  end

  it "renders the title, description, primary, and secondaries without linking the card" do
    render_card

    expect(page).to have_css("h3", text: "User Authentication")
    expect(page).to have_text("Manage users and sign-in for this organization.")
    expect(page).not_to have_link("User Authentication")
    expect(page).to have_link("Users", href: "/users")
    expect(page).to have_css("a[data-module-link='primary']", text: "Users")
    expect(page).to have_link("Security Log", href: "/events")
    expect(page).to have_link("Sign up", href: "/sign-up")
    expect(page).to have_css("a[data-module-link='secondary']", text: "Security Log")
    expect(page).to have_css("a[data-module-link='secondary']", count: 2)
    expect(page).not_to have_css("a.btn-primary, a.btn-secondary")
    expect(page).to have_css("article.h-full")
    expect(page).to have_css("span.size-9.bg-danger-subtle")
    expect(page).not_to have_css("details")
    expect(page).not_to have_css("[data-controller]")
    expect(page).not_to have_css("[data-action]")
  end

  it "omits the primary link when primary is nil and still renders secondaries" do
    render_card(primary: nil)

    expect(page).not_to have_link("Users")
    expect(page).to have_link("Security Log", href: "/events")
    expect(page).to have_css("a[data-module-link='secondary']")
    expect(page).not_to have_css("a[data-module-link='primary']")
  end

  it "omits the footer when there are no primary or secondary links" do
    render_card(primary: nil, secondaries: [])

    expect(page).to have_css("h3", text: "User Authentication")
    expect(page).not_to have_css("a")
    expect(page).not_to have_css(".border-t")
  end

  it "tints only the icon well for an unknown module key" do
    render_card(key: "custom_future", name: "Future", description: "On.", primary: nil, secondaries: [])

    expect(page).to have_css("span.size-9.bg-surface-active")
    expect(page).not_to have_css(".card.bg-surface-active")
  end
end
