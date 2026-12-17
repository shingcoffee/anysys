# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpComposeDialogComponent, type: :component do
  def render_dialog(action: "/1/admin/support_tickets")
    render_inline(described_class.new(action: action))
  end

  it "renders a self-managed contact-support dialog with a multipart form and dropzone" do
    render_dialog
    expect(page).to have_css(
      "[data-controller='help-compose']" \
      "[data-action='help-compose:open@window->help-compose#open keydown@document->help-compose#closeOnEscape']",
      visible: :all
    )
    expect(page).to have_css("[role='dialog'][aria-labelledby='help-compose-title']", visible: :all)
    expect(page).to have_css("#help-compose-title", text: "Contact support", visible: :all)
    expect(page).to have_text("The support team replies in this app.")
    expect(page).to have_css("form[action='/1/admin/support_tickets'][enctype='multipart/form-data']", visible: :all)
    expect(page).to have_field("support_ticket[subject]", visible: :all)
    expect(page).to have_field("support_ticket[body]", visible: :all)
    expect(page).to have_css("input[placeholder='What do you need help with?']", visible: :all)
    expect(page).to have_css("input[name='support_ticket[images][]']", visible: :all)
    expect(page).to have_css("[data-controller='help-attachments']", visible: :all)
    expect(page).to have_css("[data-action='click->help-compose#close']", visible: :all, count: 3)
    expect(page).not_to have_css("[data-action*='help-menu']", visible: :all)
  end

  it "accepts images only" do
    render_dialog
    expect(page).to have_css("input[type='file'][accept='#{Help::AttachmentRules.image_accept}']", visible: :all)
  end
end
