# frozen_string_literal: true

require "rails_helper"

RSpec.describe Authentication::SignUpContinuation do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }
  let(:user) { create(:user, :member, customer: customer) }
  let(:journey) do
    create(:journey, :launched, customer: customer, audience_admin: false, audience_member: true)
  end

  def continue(return_to:, for_user: user)
    described_class.call(user: for_user, return_to: return_to)
  end

  def claim
    People::PendingClaim.find_by(user_id: user.id)
  end

  it "records a journey_key claim for a launched member journey" do
    expect {
      continue(return_to: "/#{customer.id}/journeys/#{journey.key}")
    }.to change(People::PendingClaim, :count).by(1)

    expect(claim).to have_attributes(
      customer_id: customer.id,
      created_user: true,
      continuation: { "journey_key" => journey.key }
    )
  end

  it "ignores a query string on an otherwise matching return path" do
    continue(return_to: "/#{customer.id}/journeys/#{journey.key}?utm=1&next=/elsewhere")

    expect(claim.continuation).to eq("journey_key" => journey.key)
  end

  it "returns nil and records no claim for other tenant, draft, non-member, malformed, or missing return_to" do
    draft = create(:journey, customer: customer, audience_admin: false, audience_member: true)
    admin_only = create(:journey, :launched, customer: customer)
    foreign = create(:journey, :launched, customer: other, audience_admin: false, audience_member: true)
    matching = "/#{customer.id}/journeys/#{journey.key}"

    cases = [
      [user, "/#{other.id}/journeys/#{foreign.key}"],
      [user, "/#{customer.id}/journeys/#{draft.key}"],
      [user, "/#{customer.id}/journeys/#{admin_only.key}"],
      [user, "/#{customer.id}/journeys/"],
      [user, "/#{customer.id}/journeys/Not-Valid"],
      [user, "/#{customer.id}/pages/#{journey.key}"],
      [user, matching.sub(%r{\A/}, "")],
      [user, "https://evil.example#{matching}"],
      [user, nil],
      [user, 12],
      [user, { "path" => matching }],
      [user, :symbol],
      [nil, matching],
      [Authentication::User.new, matching]
    ]

    cases.each do |for_user, return_to|
      result = continue(return_to: return_to, for_user: for_user)
      expect(result).to be_nil
    end

    expect(People::PendingClaim.where(user_id: user.id)).to be_empty
  end

  # "".split("?", 2) is [] so path is nil and matching_journey raises.
  it "returns nil and does not raise for an empty-string return_to" do
    expect {
      expect(continue(return_to: "")).to be_nil
    }.not_to raise_error
    expect(claim).to be_nil
  end
end
