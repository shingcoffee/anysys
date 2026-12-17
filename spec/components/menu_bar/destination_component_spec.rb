# frozen_string_literal: true

require "rails_helper"

RSpec.describe MenuBar::DestinationComponent, type: :component do
  let(:email) { MenuRegistry.item(:communication).children.find { |child| child.key == :email } }
  let(:home) { MenuRegistry.item(:home) }

  it "renders an icon tile, label and summary" do
    render_inline described_class.new(item: email, path: "/1/admin/modules/emails/send_activities", active: false)

    link = page.find("a[href='/1/admin/modules/emails/send_activities']")
    expect(link["aria-current"]).to be_nil
    expect(link[:class]).to include("hover:bg-surface-hover")
    expect(link).to have_css("span.border-border-subtle svg[aria-hidden='true']")
    expect(link).to have_css("span.text-text-primary", text: "Email")
    expect(link).to have_css("span.text-text-muted", text: "Send emails and track delivery")
  end

  it "marks the current destination" do
    render_inline described_class.new(item: email, path: "/1/admin/modules/emails/send_activities", active: true)

    link = page.find("a[aria-current='page']")
    expect(link[:class]).to include("bg-accent-subtle")
    expect(link).to have_css("span.border-accent-muted.text-accent svg")
    expect(link).to have_css("span.text-accent-text", text: "Email")
  end

  it "omits the summary when the destination has none" do
    render_inline described_class.new(item: home, path: "/1/admin/dashboard", active: false)

    expect(page).to have_link("Home", href: "/1/admin/dashboard")
    expect(page).not_to have_css("span.text-text-muted")
  end
end
