# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Activities::DestroyPage do
  let_it_be(:customer) { create(:customer) }
  let(:site) { create(:website, customer: customer) }

  before { Current.customer = customer }
  after  { Current.customer = nil }

  it "refuses to destroy the home page" do
    home = create(:website_page, :home, website: site, customer: customer)
    result = described_class.call(page: home)

    expect(result.success?).to be(false)
    expect(result.errors).to include(I18n.t("website.errors.home_required"))
    expect(WebsitePage.find_by(id: home.id)).to eq(home)
  end

  it "refuses a page promoted to home after it was loaded, keeping the site's new home" do
    old_home = create(:website_page, :home, website: site, customer: customer)
    page = create(:website_page, website: site, customer: customer, slug: "about")
    stale = WebsitePage.find(page.id)
    promoted = Websites::Activities::SavePage.call(page: WebsitePage.find(page.id), params: { home: true })
    expect(promoted.success?).to be(true)

    result = described_class.call(page: stale)

    expect(result.success?).to be(false)
    expect(result.errors).to include(I18n.t("website.errors.home_required"))
    expect(WebsitePage.find_by(id: page.id)).to have_attributes(home: true)
    expect(old_home.reload.home).to be(false)
  end

  it "takes the customer lock that home promotion takes" do
    create(:website_page, :home, website: site, customer: customer)
    page = create(:website_page, website: site, customer: customer, slug: "about")
    allow(PageShortcuts::Collisions).to receive(:with_customer_lock).and_call_original

    described_class.call(page: page)

    expect(PageShortcuts::Collisions).to have_received(:with_customer_lock).with(customer_id: customer.id)
  end

  it "reports a page already deleted by another request as gone" do
    create(:website_page, :home, website: site, customer: customer)
    page = create(:website_page, website: site, customer: customer, slug: "about")
    WebsitePage.where(id: page.id).delete_all

    expect(described_class.call(page: page).success?).to be(true)
  end

  it "destroys a non-home page" do
    create(:website_page, :home, website: site, customer: customer)
    page = create(:website_page, website: site, customer: customer, slug: "about")

    expect { described_class.call(page: page) }.to change(WebsitePage, :count).by(-1)
  end
end
