# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::ZammadUser, type: :model do
  it "maps one Anysys user to a Zammad user id" do
    customer = create(:customer)
    admin = create(:user, :admin, customer: customer)
    row = create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 44)
    expect(row.user_id).to eq(admin.id)
    expect(row.customer_id).to eq(customer.id)
  end

  it "never maps one Zammad user id to two Anysys users" do
    first = create(:customer)
    second = create(:customer)
    create(:support_zammad_user, customer: first, user: create(:user, :admin, customer: first), zammad_user_id: 44)

    expect {
      described_class.create!(customer_id: second.id, user: create(:user, :admin, customer: second), zammad_user_id: 44)
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
