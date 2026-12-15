# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Sources::PlatformAnnouncements do
  let(:customer) { create(:customer, name: "Acme") }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:member) { create(:user, :member, customer: customer) }
  let(:now) { Time.zone.parse("2026-08-29 12:00:00") }

  def context_for(user:, customer: self.customer, **opts)
    Banners::Context.new(user: user, customer: customer, now: now, **opts)
  end

  it "is registered with the other banner sources" do
    expect(Banners::Sources.all).to include(
      described_class,
      Banners::Sources::PlatformContext,
      Banners::Sources::BillingPurchasePrompt
    )
  end

  describe "viewer gating" do
    before { create(:platform_announcement, :published, :all_customers) }

    it "returns nothing for a member" do
      expect(described_class.messages(context_for(user: member))).to eq([])
    end

    it "returns nothing when there is no signed-in viewer" do
      expect(described_class.messages(context_for(user: nil))).to eq([])
    end

    it "emits for a tenant admin" do
      expect(described_class.messages(context_for(user: admin))).not_to be_empty
    end

    it "emits for a platform owner, including when acting as this tenant" do
      owner = find_or_create_platform_owner
      expect(described_class.messages(context_for(user: owner))).not_to be_empty
      expect(
        described_class.messages(context_for(user: owner, platform_owner_context: true))
      ).not_to be_empty
    end

    it "emits for an admin of another tenant (parity with the old viewer_allowed? check)" do
      other_admin = create(:user, :admin)
      expect(described_class.messages(context_for(user: other_admin))).not_to be_empty
    end
  end

  describe "mapping" do
    it "maps title, English body, severity, and a permanent titled dismissal" do
      announcement = create(
        :platform_announcement, :published, :all_customers, :warning,
        title: "Scheduled maintenance", body_en: "Back at 02:00 UTC."
      )

      message = described_class.messages(context_for(user: admin)).first
      expect(message.key).to eq("platform_announcements-#{announcement.id}")
      expect(message.source).to eq(:platform_announcements)
      expect(message.severity).to eq(:warning)
      expect(message.title).to eq("Scheduled maintenance")
      expect(message.body).to eq("Back at 02:00 UTC.")
      expect(message.actions).to eq([])
      expect(message.dismissal.label).to eq("Dismiss announcement: Scheduled maintenance")
      expect(message.dismissal.ttl).to be_nil
    end

    it "renders the Chinese body when the locale is zh-CN" do
      create(:platform_announcement, :published, :all_customers, body_zh: "系统将进行维护。")

      I18n.with_locale(:"zh-CN") do
        expect(described_class.messages(context_for(user: admin)).first.body).to eq("系统将进行维护。")
      end
    end

    it "adds Learn more only when link_url is present" do
      with_link = create(
        :platform_announcement, :published, :all_customers, link_url: "https://status.example.com"
      )
      create(:platform_announcement, :published, :all_customers, link_url: nil)
      with_link.update_column(:created_at, now - 1.day)

      messages = described_class.messages(context_for(user: admin))
      linked = messages.find { |row| row.key == "platform_announcements-#{with_link.id}" }
      blank = messages.find { |row| row.key != linked.key }

      expect(linked.actions).to contain_exactly(
        have_attributes(label: "Learn more", href: "https://status.example.com", external: true)
      )
      expect(blank.actions).to eq([])
    end

    it "prefilters dismissed announcement ids so they do not consume the resolver cap" do
      kept = create(:platform_announcement, :published, :all_customers, body_en: "Kept")
      dismissed = create(:platform_announcement, :published, :all_customers, body_en: "Hidden")
      BannerDismissal.record!(
        customer_id: customer.id, user_id: admin.id,
        key: "platform_announcements-#{dismissed.id}", expires_at: nil
      )

      expect(described_class.messages(context_for(user: admin)).map(&:key))
        .to eq([ "platform_announcements-#{kept.id}" ])
    end
  end
end
