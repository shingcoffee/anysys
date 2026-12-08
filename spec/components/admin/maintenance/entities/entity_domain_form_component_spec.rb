# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Entities::EntityDomainFormComponent, type: :component do
  let(:customer) { create(:customer) }
  let!(:skeleton) { create(:page_skeleton, key: "soft_indigo", name: "Soft indigo") }
  let(:domain) { build(:entity_domain, customer: customer, name: "Academics") }

  it "groups details and the page skeleton picker into separate cards with a submit bar" do
    render_inline(described_class.new(domain: domain, customer_id: customer.id))

    expect(page).to have_css("section[aria-labelledby='entity-domain-details-heading']")
    expect(page).to have_field("entity_domain[name]", with: "Academics")
    expect(page).to have_field("entity_domain[description]")
    expect(page).to have_css("section[aria-labelledby='entity-domain-page-skeleton-heading']",
                             text: I18n.t("platform_page_skeletons.domain.hint"))
    expect(page).to have_button(I18n.t("maint_core.entity_domains.form.create"))
    expect(page).to have_link(I18n.t("common.actions.cancel"))
  end

  it "renders the page skeleton picker with a none option and the catalog skeletons" do
    render_inline(described_class.new(domain: domain, customer_id: customer.id))

    expect(page).to have_css("[data-controller='page-skeleton-picker']")
    expect(page).to have_css("input#entity-domain-page-skeleton-option-none[checked]", visible: :all)
    expect(page).to have_css("label", text: I18n.t("platform_page_skeletons.domain.none"))
    expect(page).to have_css("input[name='entity_domain[page_skeleton_key]'][value='soft_indigo']", visible: :all)
    expect(page).to have_css("label", text: "Soft indigo")
  end

  it "checks the stored skeleton and previews it" do
    domain.page_skeleton_key = skeleton.key
    render_inline(described_class.new(domain: domain, customer_id: customer.id))

    expect(page).to have_css("input#entity-domain-page-skeleton-option-soft_indigo[checked]", visible: :all)
    expect(page).to have_css("iframe[src$='/page_skeletons/soft_indigo/preview?embed=1']", visible: :all)
  end
end
