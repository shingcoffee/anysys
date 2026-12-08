# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Entities::EntityDomainFormComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:domain) { build(:entity_domain, customer: customer, name: "Academics") }

  before do
    allow(PageSkeletons::Catalog).to receive(:skeleton_options).and_return([["Soft indigo", "soft_indigo"]])
  end

  it "renders a page skeleton select with a blank none option" do
    render_inline(described_class.new(domain: domain, customer_id: customer.id))
    expect(page).to have_select("entity_domain[page_skeleton_key]")
    expect(page).to have_select("entity_domain[page_skeleton_key]", with_options: [
      I18n.t("platform_page_skeletons.domain.none"),
      "Soft indigo"
    ])
    expect(page).to have_text(I18n.t("platform_page_skeletons.domain.hint"))
  end
end
