# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::StatusCardComponent, type: :component do
  it "renders the label, value, and CTA link" do
    render_inline(described_class.new(
      label: "Profile", value: "Complete", icon: :user,
      cta_label: "Update profile", cta_path: "/123/member/profile"
    ))

    expect(page).to have_text("Profile")
    expect(page).to have_text("Complete")
    expect(page).to have_link("Update profile", href: "/123/member/profile")
  end

  it "renders an icon for the given symbol" do
    render_inline(described_class.new(
      label: "Security", value: "On", icon: :shield_check,
      cta_label: "Manage", cta_path: "/x"
    ))

    expect(page).to have_css("[data-icon='shield_check']")
  end

  it "makes the whole card one link to the CTA path" do
    render_inline(described_class.new(
      label: "Security", value: "2FA off", icon: :shield_check,
      cta_label: "Manage security", cta_path: "/123/member/security", tone: :warning
    ))

    card = page.find("a[data-member-card]")
    expect(card[:href]).to eq("/123/member/security")
    expect(card).to have_text("Security")
    expect(card).to have_text("2FA off")
    expect(card).to have_text("Manage security")
    expect(page).to have_css("a", count: 1)
  end
end
