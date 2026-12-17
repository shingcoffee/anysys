# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Help", type: :request do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }

  def breadcrumb_links
    Nokogiri::HTML(response.body).css("nav[aria-label='#{I18n.t("common.aria.breadcrumb")}'] a").map { |a| [a.text.strip, a["href"]] }
  end

  it "renders the Help home with only this customer's recent tickets" do
    create(:support_zammad_settings)
    mine = create(:support_ticket, customer: customer, user: admin, title: "Our ticket")
    create(:support_ticket, title: "Another tenant's ticket")
    sign_in(admin)

    get admin_help_path(customer.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Our ticket", admin_support_ticket_path(customer.id, mine))
    expect(response.body).not_to include("Another tenant&#39;s ticket", "Another tenant's ticket")
    expect(response.body).to include(I18n.t("support.ui.home.description"))
  end

  it "caps recent tickets" do
    create_list(:support_ticket, Admin::HelpController::RECENT_TICKETS + 1, customer: customer, user: admin)
    sign_in(admin)

    get admin_help_path(customer.id)

    expect(Nokogiri::HTML(response.body).css("section[aria-labelledby='help-home-tickets-title'] li").size)
      .to eq(Admin::HelpController::RECENT_TICKETS)
  end

  it "lets the platform owner open it without tickets" do
    create(:support_ticket, customer: customer)
    sign_in(find_or_create_platform_owner)

    get admin_help_path(customer.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("support.ui.home.desk.action"))
    expect(response.body).not_to include(I18n.t("support.ui.home.tickets.title"))
  end

  it "refuses members" do
    sign_in(create(:user, :member, customer: customer))
    get admin_help_path(customer.id)
    expect(response).not_to have_http_status(:ok)
  end

  it "refuses another tenant's admin" do
    sign_in(create(:user, :admin))
    get admin_help_path(customer.id)
    expect(response).not_to have_http_status(:ok)
  end

  describe "breadcrumbs" do
    before { sign_in(admin) }

    it "roots the ticket list and thread at Help home" do
      ticket = create(:support_ticket, customer: customer, user: admin, title: "Thread title")
      allow(Support::Activities::FetchThread).to receive(:call).and_return(Support::Result.ok([]))

      get admin_support_tickets_path(customer.id)
      expect(breadcrumb_links).to eq([["Help", admin_help_path(customer.id)]])

      get admin_support_ticket_path(customer.id, ticket)
      expect(breadcrumb_links).to eq([["Help", admin_help_path(customer.id)],
                                      ["Support tickets", admin_support_tickets_path(customer.id)]])
      expect(response.body).to include("##{ticket.number}")
    end

    it "roots the documentation at Help home" do
      get admin_help_docs_path(customer.id, locale: :en)
      expect(breadcrumb_links).to eq([["Help", admin_help_path(customer.id)]])
    end
  end
end
