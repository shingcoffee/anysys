# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpMenuComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:platform_id) { Authentication::User::PLATFORM_CUSTOMER_ID }

  def render_help(user: admin, customer_id: customer.id)
    render_inline(described_class.new(user: user, customer_id: customer_id))
  end

  context "for a tenant admin with the support desk configured" do
    before { create(:support_zammad_settings) }

    it "offers Contact support, Support tickets, Documentation, and Help home" do
      render_help

      expect(page).to have_css("button[aria-label='Help'][id='#{described_class::TRIGGER_ID}']")
      expect(page).to have_content("Find answers or contact the support team.")
      expect(page).to have_css("[role='menuitem']", count: 4)
      expect(page).to have_css(
        "button[role='menuitem'][data-controller='help-compose-launcher']" \
        "[data-action='click->help-menu#close click->help-compose-launcher#open']" \
        "[data-help-compose-launcher-return-focus-value='##{described_class::TRIGGER_ID}']",
        text: "Contact support"
      )
      expect(page).to have_link("Support tickets", href: admin_support_tickets_path(customer.id))
      expect(page).to have_link("Documentation", href: admin_help_docs_path(customer.id, locale: :en))
      expect(page).to have_link("Help home", href: admin_help_path(customer.id))
      expect(page).not_to have_link("Support desk settings")
      expect(page).not_to have_text("Notify platform owner")
    end

    it "renders the single contact-support dialog posting a ticket" do
      render_help

      expect(page).to have_css("[data-controller='help-compose']", visible: :all, count: 1)
      expect(page).to have_css("form[action='#{admin_support_tickets_path(customer.id)}']", visible: :all)
    end

    it "badges unread support replies for this admin only" do
      create(:support_ticket, :with_agent_reply, customer: customer, user: admin)
      create(:support_ticket, :with_agent_reply, customer: customer, user: admin)
      create(:support_ticket, customer: customer, user: admin)
      create(:support_ticket, :with_agent_reply)
      render_help

      expect(page).to have_css("[data-help-menu-unread='2']")
      expect(page).to have_css(".sr-only", text: "2 unread")
    end

    it "shows no badge when every reply is read" do
      ticket = create(:support_ticket, :with_agent_reply, customer: customer, user: admin)
      SupportTicketRead.record!(support_ticket: ticket, user_id: admin.id)
      render_help

      expect(page).not_to have_css("[data-help-menu-unread]")
    end
  end

  it "disables Contact support without a dialog when the support desk is not configured" do
    render_help

    expect(page).to have_css("[role='menuitem'][aria-disabled='true']", text: "Contact support")
    expect(page).to have_text("Support is temporarily unavailable")
    expect(page).not_to have_css("[data-controller~='help-compose-launcher']")
    expect(page).not_to have_css("[data-controller='help-compose']", visible: :all)
    expect(page).to have_link("Support tickets")
  end

  it "gives the platform owner Documentation and the support desk instead of tickets" do
    create(:support_zammad_settings)
    render_help(user: find_or_create_platform_owner, customer_id: platform_id)

    expect(page).not_to have_text("Contact support")
    expect(page).not_to have_link("Support tickets")
    expect(page).to have_link("Documentation", href: admin_help_docs_path(platform_id, locale: :en))
    expect(page).to have_link("Support desk settings", href: admin_maintenance_platform_support_desk_path(platform_id))
    expect(page).to have_link("Help home", href: admin_help_path(platform_id))
    expect(page).not_to have_css("[data-controller='help-compose']", visible: :all)
  end

  it "keeps the visited customer for the owner's docs but the platform prefix for the support desk" do
    render_help(user: find_or_create_platform_owner)

    expect(page).to have_link("Documentation", href: admin_help_docs_path(customer.id, locale: :en))
    expect(page).to have_link("Support desk settings", href: admin_maintenance_platform_support_desk_path(platform_id))
  end

  it "renders nothing for a member, an anonymous visitor, or without a customer" do
    expect(render_help(user: create(:user, :member, customer: customer)).to_html).to be_blank
    expect(render_help(user: nil).to_html).to be_blank
    expect(render_help(customer_id: nil).to_html).to be_blank
  end

  it "localizes the menu" do
    I18n.with_locale(:"zh-CN") do
      render_help

      expect(page).to have_link("文档", href: admin_help_docs_path(customer.id, locale: :"zh-CN"))
      expect(page).to have_content("客户指南与操作说明")
      expect(page).to have_link("支持工单")
      expect(page).to have_link("帮助首页")
    end
  end
end
