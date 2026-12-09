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

    it "files builtin items under no domain" do
      home = described_class.items_for(user).find { |i| i.key == :builtin_home }
      expect(home.domain_id).to be_nil
    end

    it "carries the surface's domain and routes a surface without a path segment by its key" do
      surface = instance_double(Member::EffectiveSurface, key: :entity_7, label: "Orders", icon: :rectangle_stack,
                                                          domain_id: 42, descriptor: Object.new)
      item = described_class.item_from_effective(surface)

      expect(item.domain_id).to eq(42)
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

      it "shows page links by default and omits one an admin turns off" do
        expect(described_class.items_for(user).map(&:key)).to include(:"page_#{page.id}")

        Member::SurfaceSetting.create!(customer: customer, surface_key: "page_#{page.id}", source_key: "pages", enabled: false)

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

  describe "a domain's sidebar section" do
    include JourneyPageHelpers

    let(:domain) { create(:entity_domain, customer: customer, name: "Academics") }
    let(:entity) do
      create(:entity, customer: customer, name: "Enrolment",
                      property_schema: [{ "name" => "Title", "name_slug" => "title", "html_type" => "text" }].to_json)
    end

    def member_page(action_key)
      journey_page(entity, action_key: action_key, fields: [journey_text_field("title")],
                           audience_admin: false, audience_member: true)
    end

    def member_journey(key, first:, position:)
      create(:journey, :launched, customer: customer, entity_domain: domain, key: key, name: key.humanize,
                                  position: position, visible_audiences: %w[member], definition: {
                                    "steps" => [{ "key" => "start", "kind" => "create", "action_key" => first },
                                                { "key" => "finish", "kind" => "finish",
                                                  "target" => { "kind" => "record", "step" => "start" } }]
                                  }.to_json)
    end

    it "lists the domain's journeys in their order, then its pages, then its record lists" do
      EntityDomainMembership.create!(customer: customer, entity_domain: domain, entity: entity)
      Member::SurfaceSetting.create!(customer: customer, surface_key: "entity_#{entity.id}", source_key: "entities", enabled: true)
      browse = member_page("enrolment_browse")
      member_page("enrol_late")
      member_page("enrol_early")
      late = member_journey("late", first: "enrol_late", position: 2)
      early = member_journey("early", first: "enrol_early", position: 1)

      sections = Member::Navigation::Sections.call(described_class.items_for(user), customer: customer)

      expect(sections.map(&:label)).to eq([nil, "Academics"])
      expect(sections.first.items.map(&:key)).to eq([:builtin_home])
      expect(sections.last.items.map(&:key))
        .to eq([:"journey_#{early.id}", :"journey_#{late.id}", :"page_#{browse.id}", :"entity_#{entity.id}"])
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
