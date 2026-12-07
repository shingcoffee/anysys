# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::SettingRowComponent, type: :component do
  def render_row(content = nil, **opts)
    render_inline(described_class.new(title: "Password", icon: :key, **opts)) { content }
  end

  it "renders the title, description, and icon" do
    render_row(description: "Replace your password.")

    row = page.find("[data-member-setting-row]")
    expect(row).to have_css("h3", text: "Password")
    expect(row).to have_text("Replace your password.")
    expect(row).to have_css("[data-icon='key'] svg path[d='#{described_class::ICON_PATHS[:key]}']")
  end

  it "renders the block content as the row action" do
    render_row('<a href="/change">Change password</a>'.html_safe)

    expect(page).to have_link("Change password", href: "/change")
  end

  it "renders an optional status badge" do
    render_row(badge: { label: "2FA off", tone: :warning })

    expect(page).to have_css("span.badge.badge-warning", text: "2FA off")
  end

  it "omits the description, badge, and action when not given" do
    render_row

    expect(page).not_to have_css(".badge")
    expect(page).not_to have_css("a")
    expect(page).to have_css("[data-member-setting-row] > div", count: 1)
  end

  it "tints the icon well by tone" do
    render_row(tone: :success)
    expect(page.find("[data-icon='key']")[:class]).to include("bg-emerald-50")

    render_row(tone: :warning)
    expect(page.find("[data-icon='key']")[:class]).to include("bg-amber-50")

    render_row
    expect(page.find("[data-icon='key']")[:class]).to include("bg-neutral-900/[0.04]")
  end

  it "raises on an unknown icon" do
    expect { render_row(icon: :nope) }.to raise_error(KeyError)
  end
end
