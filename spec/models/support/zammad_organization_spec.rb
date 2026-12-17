# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::ZammadOrganization, type: :model do
  it "is tenant-scoped onto the customer" do
    customer = create(:customer)
    row = create(:support_zammad_organization, customer: customer, zammad_organization_id: 9)
    expect(row.customer_id).to eq(customer.id)
    expect(described_class.for_customer(customer.id)).to contain_exactly(row)
  end

  it "never maps one Zammad organization id to two customers" do
    create(:support_zammad_organization, customer: create(:customer), zammad_organization_id: 9)

    expect {
      described_class.create!(customer_id: create(:customer).id, zammad_organization_id: 9)
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
