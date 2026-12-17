# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Access do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:member) { create(:user, :member, customer: customer) }
  let(:owner) { find_or_create_platform_owner }

  describe ".requester?" do
    it "admits a tenant admin with a customer context" do
      expect(described_class.requester?(admin, customer.id)).to be true
    end

    it "refuses the platform owner, members, anonymous visitors, and a missing customer" do
      expect(described_class.requester?(owner, customer.id)).to be false
      expect(described_class.requester?(member, customer.id)).to be false
      expect(described_class.requester?(nil, customer.id)).to be false
      expect(described_class.requester?(admin, nil)).to be false
    end
  end

  describe ".can_open_ticket?" do
    it "is false until the support desk is configured" do
      expect(described_class.can_open_ticket?(admin, customer.id)).to be false
      expect(Support::ZammadSettings.count).to eq(0)
    end

    it "is false when the settings row exists without credentials" do
      create(:support_zammad_settings, api_token: nil)
      expect(described_class.can_open_ticket?(admin, customer.id)).to be false
    end

    it "is true for a requester once the support desk is configured" do
      create(:support_zammad_settings)
      expect(described_class.can_open_ticket?(admin, customer.id)).to be true
      expect(described_class.can_open_ticket?(owner, customer.id)).to be false
    end
  end
end
