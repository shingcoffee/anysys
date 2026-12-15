# frozen_string_literal: true

require "rails_helper"

RSpec.describe BannerDismissal do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:now) { Time.zone.parse("2026-12-15 12:00:00") }

  describe ".active_keys" do
    it "returns an empty Set without a user or customer" do
      expect(described_class.active_keys(user_id: nil, customer_id: customer.id, now: now)).to eq(Set.new)
      expect(described_class.active_keys(user_id: admin.id, customer_id: nil, now: now)).to eq(Set.new)
    end

    it "includes permanent and unexpired keys for this user in this tenant" do
      other_admin = create(:user, :admin, customer: customer)
      other_customer = create(:customer)
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "keep-permanent", expires_at: nil)
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "keep-ttl", expires_at: now + 1.hour)
      create(:banner_dismissal, customer: customer, user: admin, banner_key: "expired", expires_at: now)
      create(:banner_dismissal, customer: customer, user: other_admin, banner_key: "other-user", expires_at: nil)
      create(:banner_dismissal, customer: other_customer, user: admin, banner_key: "other-tenant", expires_at: nil)

      expect(described_class.active_keys(user_id: admin.id, customer_id: customer.id, now: now))
        .to eq(Set.new(%w[keep-permanent keep-ttl]))
    end
  end

  describe ".record!" do
    it "persists the acknowledgement" do
      row = described_class.record!(
        customer_id: customer.id, user_id: admin.id, key: "platform_announcements-1", expires_at: nil
      )

      expect(row).to have_attributes(
        customer_id: customer.id, user_id: admin.id, banner_key: "platform_announcements-1", expires_at: nil
      )
      expect(described_class.count).to eq(1)
    end

    it "is idempotent and refreshes expires_at on repeat" do
      described_class.record!(
        customer_id: customer.id, user_id: admin.id, key: "billing_purchase_prompt-free_plan", expires_at: now + 1.day
      )

      travel_to(now + 1.hour) do
        described_class.record!(
          customer_id: customer.id, user_id: admin.id, key: "billing_purchase_prompt-free_plan",
          expires_at: Time.current + 7.days
        )
      end

      expect(described_class.count).to eq(1)
      expect(described_class.first.expires_at).to be_within(1.second).of(now + 1.hour + 7.days)
    end

    it "records the same banner separately per tenant context" do
      other = create(:customer)
      described_class.record!(
        customer_id: customer.id, user_id: admin.id, key: "platform_context", expires_at: nil
      )
      described_class.record!(
        customer_id: other.id, user_id: admin.id, key: "platform_context", expires_at: nil
      )

      expect(described_class.count).to eq(2)
    end
  end
end
