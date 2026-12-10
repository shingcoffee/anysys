# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Activities::FillPageMedia do
  let_it_be(:customer) { create(:customer) }
  let_it_be(:other_customer) { create(:customer) }

  def blank_hero(headline = "Hi")
    [{ "id" => "sec_1", "type" => "hero_split", "props" => { "headline" => headline, "visual_url" => "" } }]
  end

  def page_for(owner, **attributes)
    website = Website.find_by(customer_id: owner.id) || create(:website, customer: owner)
    create(:website_page, website: website, customer: owner, layout_key: "lumen_home", sections: blank_hero, **attributes)
  end

  it "fills blank media on the customer's pages only" do
    mine = page_for(customer)
    theirs = page_for(other_customer)

    result = described_class.call(customer_id: customer.id)

    expect(result.success?).to be(true)
    expect(result.updated_ids).to eq([mine.id])
    expect(mine.reload.sections.first.dig("props", "visual_url")).to start_with(Websites::Media::HOST)
    expect(theirs.reload.sections).to eq(blank_hero)
  end

  it "fills from the page as it is under the customer lock, keeping an edit saved before it" do
    page = page_for(customer)
    stale = WebsitePage.find(page.id)
    Websites::Activities::SavePage.call(page: stale, params: { sections: blank_hero("Edited") }, structure_editable: true)
    allow(PageShortcuts::Collisions).to receive(:with_customer_lock).and_call_original

    described_class.call(customer_id: customer.id)

    expect(PageShortcuts::Collisions).to have_received(:with_customer_lock).with(customer_id: customer.id)
    expect(page.reload.sections.first["props"]).to include("headline" => "Edited")
  end

  it "leaves pages that need nothing untouched" do
    page = page_for(customer)
    described_class.call(customer_id: customer.id)
    filled = page.reload.attributes

    expect(described_class.call(customer_id: customer.id).updated_ids).to eq([])
    expect(page.reload.attributes).to eq(filled)
  end
end
