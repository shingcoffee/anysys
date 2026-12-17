# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpHomeComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:platform_id) { Authentication::User::PLATFORM_CUSTOMER_ID }
  let(:guide_groups) do
    CustomerDocs::Repository.new(customer_id: customer.id, locale: :en, route_options: { locale: :en }).guide_groups
  end

  def render_home(user: admin, tickets: [])
    render_inline(described_class.new(user: user, customer_id: customer.id, recent_tickets: tickets,
                                      guide_groups: guide_groups))
  end

  context "for a tenant admin" do
    before { create(:support_zammad_settings) }

    it "offers Contact support through the shared dialog launcher" do
      render_home

      expect(page).to have_css("h2", text: "Contact support")
      expect(page).to have_css(
        "button[data-controller='help-compose-launcher'][data-action='help-compose-launcher#open']",
        text: "Contact support"
      )
      expect(page).not_to have_css("[data-controller='help-compose']", visible: :all)
    end

    it "lists recent tickets with number, status, and unread state" do
      unread = create(:support_ticket, :with_agent_reply, customer: customer, user: admin, title: "Billing question")
      read = create(:support_ticket, customer: customer, user: admin, title: "Export issue")
      render_home(tickets: [unread, read])

      expect(page).to have_link(href: admin_support_ticket_path(customer.id, unread), text: "Billing question")
      expect(page).to have_link(href: admin_support_ticket_path(customer.id, read), text: "Export issue")
      expect(page).to have_text("##{unread.number}")
      expect(page).to have_css("[aria-label='#{I18n.t("help.unread")}']", count: 1)
      expect(page).to have_link("View all tickets", href: admin_support_tickets_path(customer.id))
    end

    it "shows the empty ticket state" do
      render_home

      expect(page).to have_text(I18n.t("support.ui.list.empty_title"))
      expect(page).to have_link("View all tickets")
    end
  end

  it "explains that support is unavailable when the desk is not configured" do
    render_home

    expect(page).to have_css("[role='status']", text: "Support is temporarily unavailable. Please try again later.")
    expect(page).not_to have_css("[data-controller='help-compose-launcher']")
  end

  it "gives the platform owner the support desk card instead of contact and tickets" do
    render_home(user: find_or_create_platform_owner)

    expect(page).to have_css("h2", text: "Support desk")
    expect(page).to have_link("Open support desk settings", href: admin_maintenance_platform_support_desk_path(platform_id))
    expect(page).not_to have_text("Contact support")
    expect(page).not_to have_text("Recent tickets")
  end

  it "indexes the customer guides with a search box" do
    render_home

    expect(page).to have_css("form[action='#{admin_help_docs_path(customer.id, locale: :en)}'][method='get'] input[name='q']")
    expect(page).to have_css("form input[type='hidden'][name='locale'][value='en']", visible: :all)
    first_guide = guide_groups.first.entries.first
    expect(page).to have_link(first_guide.title, href: first_guide.path)
    expect(page).to have_text(I18n.t("customer_docs.groups.#{guide_groups.first.key}"))
    expect(page).to have_link(I18n.t("customer_docs.home_link"), href: admin_help_docs_path(customer.id, locale: :en))
  end

  it "localizes the page" do
    I18n.with_locale(:"zh-CN") do
      render_home(user: find_or_create_platform_owner)

      expect(page).to have_link("打开支持台设置")
      expect(page).to have_text("文档")
    end
  end
end
