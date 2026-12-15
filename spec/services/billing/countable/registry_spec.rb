# frozen_string_literal: true
require "rails_helper"

RSpec.describe Billing::Countable::Registry do
  it "publishes only authoritative quotas" do
    expect(described_class.keys).to eq(%w[page entity member domain email sms payment user ai_conversation website_page])
    expect { described_class.count_for("storage", create(:customer)) }.to raise_error(ArgumentError)
  end

  it "counts usage-based items per calendar month and resources as totals" do
    monthly = described_class.all.select { |definition| definition.period == "monthly" }.map(&:key)
    expect(monthly).to contain_exactly("email", "sms", "payment", "ai_conversation")
  end

  it "has a label, description, unit and category in every locale" do
    %i[en zh-CN].each do |locale|
      I18n.with_locale(locale) do
        described_class.all.each do |definition|
          %i[default_label default_description default_unit default_category].each do |attribute|
            expect(definition.public_send(attribute)).not_to include("translation missing")
          end
        end
      end
    end
  end

  it "counts member-role users and excludes tenant admins and other tenants" do
    customer = create(:customer)
    baseline = described_class.count_for("member", customer)
    create(:user, :member, customer: customer)
    create(:user, :admin, customer: customer)
    create(:user, :member, customer: customer, status: :trashed)
    create(:user, :member, customer: create(:customer))
    expect(described_class.count_for("member", customer)).to eq(baseline + 1)
  end

  it "counts live users of every role within the tenant" do
    customer = create(:customer)
    baseline = described_class.count_for("user", customer)
    create(:user, :member, customer: customer)
    create(:user, :admin, customer: customer)
    create(:user, :member, customer: customer, status: :trashed)
    create(:user, :member, customer: create(:customer))
    expect(described_class.count_for("user", customer)).to eq(baseline + 2)
  end

  it "counts pages/entities within the requested tenant regardless of Current" do
    customer = create(:customer)
    other = create(:customer)
    baseline = %w[page entity].to_h { |key| [key, described_class.count_for(key, customer)] }
    create(:page, customer: customer)
    # The page factory also creates its backing entity in this tenant.
    entity_count = described_class.count_for("entity", customer)
    create(:entity, customer: other)
    Current.set(customer: other) do
      expect(described_class.count_for("page", customer)).to eq(baseline["page"] + 1)
      expect(described_class.count_for("entity", customer)).to eq(entity_count)
    end
  end

  it "counts domains and website pages within the tenant" do
    customer = create(:customer)
    baseline = %w[domain website_page].to_h { |key| [key, described_class.count_for(key, customer)] }
    create(:entity_domain, customer: customer)
    create(:entity_domain, customer: create(:customer))
    create(:website_page, website: create(:website, customer: customer))
    create(:website_page, website: create(:website, customer: create(:customer)))
    expect(described_class.count_for("domain", customer)).to eq(baseline["domain"] + 1)
    expect(described_class.count_for("website_page", customer)).to eq(baseline["website_page"] + 1)
  end

  describe "monthly items" do
    let(:customer) { create(:customer) }
    let(:other) { create(:customer) }

    it "counts this month's emails that were not suppressed" do
      create(:email_message, customer: customer, status: "sent")
      create(:email_message, customer: customer, status: "failed")
      create(:email_message, customer: customer, status: "suppressed")
      create(:email_message, customer: customer, status: "sent", created_at: 1.month.ago)
      create(:email_message, customer: other, status: "sent")
      expect(described_class.count_for("email", customer)).to eq(2)
    end

    it "counts this month's SMS messages that were not suppressed" do
      create(:sms_message, customer: customer, status: "delivered")
      create(:sms_message, customer: customer, status: "suppressed")
      create(:sms_message, customer: customer, status: "delivered", created_at: 1.month.ago)
      create(:sms_message, customer: other, status: "delivered")
      expect(described_class.count_for("sms", customer)).to eq(1)
    end

    it "counts payments that succeeded this month" do
      create(:payment, customer: customer, status: "succeeded", paid_at: Time.current)
      create(:payment, customer: customer, status: "pending")
      create(:payment, customer: customer, status: "succeeded", paid_at: 1.month.ago)
      create(:payment, customer: other, status: "succeeded", paid_at: Time.current)
      expect(described_class.count_for("payment", customer)).to eq(1)
    end

    it "counts AI Assistant conversations started this month, archived or not" do
      create(:ai_assistant_conversation, customer: customer)
      create(:ai_assistant_conversation, customer: customer, archived_at: Time.current)
      create(:ai_assistant_conversation, customer: customer, created_at: 1.month.ago)
      create(:ai_assistant_conversation, customer: other)
      expect(described_class.count_for("ai_conversation", customer)).to eq(2)
    end
  end
end
