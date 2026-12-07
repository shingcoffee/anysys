# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::Navigation do
  let(:customer)        { create(:customer) }
  let(:payments_module) { find_or_create_feature_module!("payment", name: "Payments") }
  let(:user)            { create(:user, customer: customer) }

  describe ".items_for" do
    it "always returns the builtin home item" do
      keys = described_class.items_for(user).map(&:key)
      expect(keys).to include(:builtin_home)
    end

    it "leaves builtin profile and security to the account group" do
      keys = described_class.items_for(user).map(&:key)
      expect(keys).not_to include(:builtin_profile, :builtin_security)
    end

    it "includes the payments item when the customer has the payments module enabled" do
      FeatureModules::CustomerAssignment.create!(
        customer: customer, feature_module: payments_module, status: :active
      )
      keys = described_class.items_for(user).map(&:key)
      expect(keys).to include(:payments)
    end

    it "excludes the payments item when the customer does not have the payments module enabled" do
      keys = described_class.items_for(user).map(&:key)
      expect(keys).not_to include(:payments)
    end

    it "returns Item objects with label, path, and icon populated" do
      home = described_class.items_for(user).find { |i| i.key == :builtin_home }
      expect(home.label).to eq("Home")
      expect(home.path_for(customer)).to eq("/#{customer.id}/member")
      expect(home.icon).to eq(:home)
    end

    it "puts builtin items in the menu group" do
      home = described_class.items_for(user).find { |i| i.key == :builtin_home }
      expect(home.group).to eq(:menu)
      expect(home).not_to be_records
    end

    it "puts entity surfaces in the records group" do
      surface = instance_double(Member::EffectiveSurface, key: :entity_7, label: "Orders", icon: :rectangle_stack,
                                                          source_key: :entities, descriptor: Object.new)
      item = described_class.item_from_effective(surface)

      expect(item.group).to eq(:records)
      expect(item).to be_records
      expect(item.path_for(customer)).to eq("/#{customer.id}/member/entity_7")
    end

    describe "page links" do
      let!(:page) { create(:page, :launched, :for_member, customer: customer, name: "Enroll") }

      def enable_page_link!(for_customer:, for_page:)
        Member::SurfaceSetting.create!(
          customer: for_customer,
          surface_key: "page_#{for_page.id}",
          source_key: "pages",
          enabled: true
        )
      end

      it "omits page links until an admin enables them" do
        expect(described_class.items_for(user).map(&:key)).not_to include(:"page_#{page.id}")
      end

      it "builds /:cid/member/pages/<id> after an admin enables the link" do
        enable_page_link!(for_customer: customer, for_page: page)

        item = described_class.items_for(user).find { |i| i.key == :"page_#{page.id}" }
        expect(item).to be_present
        expect(item.label).to eq("Enroll")
        expect(item.path_for(customer)).to eq("/#{customer.id}/member/pages/#{page.id}")
      end

      it "never shows this tenant's page link to another tenant's member" do
        enable_page_link!(for_customer: customer, for_page: page)
        other_user = create(:user, customer: create(:customer))

        expect(described_class.items_for(other_user).map(&:key)).not_to include(:"page_#{page.id}")
      end
    end
  end

  describe ".account_items_for" do
    it "returns profile then security" do
      expect(described_class.account_items_for(user).map(&:key)).to eq(%i[builtin_profile builtin_security])
    end
  end

  describe ".sections_for" do
    it "splits menu and account items from one surface lookup" do
      expect(Member::Surfaces).to receive(:for).once.and_call_original

      menu, account = described_class.sections_for(user)
      expect(menu.map(&:key)).to include(:builtin_home)
      expect(account.map(&:key)).to eq(%i[builtin_profile builtin_security])
    end
  end

  describe ".current_key" do
    let(:items) { described_class.sections_for(user).flatten }

    def current(path) = described_class.current_key(items, customer: customer, path: path)

    it "marks home only on the portal root" do
      expect(current("/#{customer.id}/member")).to eq(:builtin_home)
      expect(current("/#{customer.id}/member/pages/7")).to be_nil
    end

    it "marks an item for its own path and anything beneath it" do
      expect(current("/#{customer.id}/member/security")).to eq(:builtin_security)
      expect(current("/#{customer.id}/member/security/mfa/setup")).to eq(:builtin_security)
    end

    it "does not match a sibling path that merely shares a prefix" do
      expect(current("/#{customer.id}/member/profiles")).to be_nil
    end

    it "marks the payments item on its sub-pages" do
      FeatureModules::CustomerAssignment.create!(
        customer: customer, feature_module: payments_module, status: :active
      )

      expect(current("/#{customer.id}/member/payments/payment_methods")).to eq(:payments)
    end
  end
end

