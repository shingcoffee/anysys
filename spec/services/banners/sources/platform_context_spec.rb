# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Sources::PlatformContext do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer, name: "Acme Industries") }
  let(:admin) { create(:user, :admin, customer: customer) }

  def context_for(user: admin, customer: self.customer, platform_owner_context: false)
    Banners::Context.new(user: user, customer: customer, platform_owner_context: platform_owner_context)
  end

  it "is registered with the other banner sources" do
    expect(Banners::Sources.all).to include(
      described_class,
      Banners::Sources::PlatformAnnouncements,
      Banners::Sources::BillingPurchasePrompt
    )
  end

  it "emits one warning banner when the platform owner is acting as a tenant" do
    messages = described_class.messages(context_for(platform_owner_context: true))

    expect(messages.size).to eq(1)
    message = messages.first
    expect(message.key).to eq("platform_context")
    expect(message.source).to eq(:platform_context)
    expect(message.severity).to eq(:warning)
    expect(message.title).to eq("Platform Admin Mode")
    expect(message.body).to eq("Acting as Acme Industries (ID: #{customer.id})")
    expect(message).not_to be_dismissible
    expect(message.actions).to contain_exactly(
      have_attributes(
        label: "Return to Platform",
        href: admin_maintenance_platform_customer_context_path(Authentication::User::PLATFORM_CUSTOMER_ID),
        primary: true,
        turbo_method: :delete
      )
    )
  end

  it "returns nothing when the viewer is not acting as another tenant" do
    expect(described_class.messages(context_for(platform_owner_context: false))).to eq([])
  end

  it "still emits for a member or other-tenant admin when acting-as is on" do
    member = create(:user, :member, customer: customer)
    other_admin = create(:user, :admin)

    expect(described_class.messages(context_for(user: member, platform_owner_context: true))).not_to be_empty
    expect(described_class.messages(context_for(user: other_admin, platform_owner_context: true))).not_to be_empty
  end

  it "renders the Chinese acting-as body" do
    I18n.with_locale(:"zh-CN") do
      message = described_class.messages(context_for(platform_owner_context: true)).first

      expect(message.title).to eq("平台管理模式")
      expect(message.body).to eq("正在操作Acme Industries（ID：#{customer.id}）")
      expect(message.actions.first.label).to eq("返回平台")
    end
  end
end
