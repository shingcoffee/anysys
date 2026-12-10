# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::Sources::Pages do
  let_it_be(:customer) { create(:customer) }

  describe "metadata" do
    it_behaves_like "member source metadata", key: :pages, editable: true, position: 30

    it { expect(described_class.name).to eq("Pages") }
    it { expect(described_class.description).to eq("Launched pages members can open.") }
  end

  describe "#surfaces" do
    subject(:surfaces) { described_class.new(customer: customer).surfaces }

    def keys
      surfaces.map(&:key)
    end

    it "lists launched tenant and shared pages with member in the set" do
      tenant = create(:page, :launched, :for_member, customer: customer, name: "Enroll")
      shared = create(:page, :shared, :launched, :member_only, name: "Shared Enroll")

      expect(keys).to include(:"page_#{tenant.id}", :"page_#{shared.id}")
    end

    it "builds one BuiltinSurface per page with key page_<id>, label, path_seg, and on by default" do
      page = create(:page, :launched, :for_member, customer: customer, name: "Enroll in course")
      surface = surfaces.find { |item| item.key == :"page_#{page.id}" }

      expect(surface).to be_a(Member::Sources::BuiltinSurface)
      expect(surface.label).to eq("Enroll in course")
      expect(surface.icon).to eq(:document_text)
      expect(surface.path_seg).to eq("pages/#{page.id}")
      expect(surface.default_enabled?).to be(true)
      expect(surface.domain_id).to be_nil
    end

    it "files a page under its entity's domain, just after the journeys" do
      entity = create(:entity, customer: customer, name: "Course",
                               property_schema: [{ "name" => "Code", "name_slug" => "code", "html_type" => "text" }].to_json)
      domain = create(:entity_domain, customer: customer)
      EntityDomainMembership.create!(customer: customer, entity_domain: domain, entity: entity)
      bound = member_page(entity, form_settings: {})
      unbound = create(:page, :launched, :for_member, customer: customer, name: "Unbound")

      by_key = surfaces.index_by(&:key)
      expect(by_key[:"page_#{bound.id}"].domain_id).to eq(domain.id)
      expect(by_key[:"page_#{unbound.id}"].domain_id).to be_nil
      expect(surfaces.map(&:default_position_or_default).uniq).to eq([described_class::DEFAULT_POSITION])
      expect(described_class::DEFAULT_POSITION).to be > Member::Sources::Journeys::DEFAULT_POSITION
    end

    it "leaves out the pages launched member journeys walk, and keeps ones only a draft or staff journey uses" do
      launched_step = create(:page, :launched, :member_only, customer: customer, action_key: "enrol_choose")
      draft_step = create(:page, :launched, :member_only, customer: customer, action_key: "enrol_waitlist")
      staff_step = create(:page, :launched, :for_member, customer: customer, action_key: "course_new")
      steps = ->(*keys) { { "steps" => keys.map { |key| { "key" => key, "kind" => "create", "action_key" => key } } }.to_json }
      create(:journey, :launched, customer: customer, visible_audiences: %w[member], definition: steps.call("enrol_choose"))
      create(:journey, customer: customer, visible_audiences: %w[member], definition: steps.call("enrol_waitlist"))
      create(:journey, :launched, customer: customer, visible_audiences: %w[admin], definition: steps.call("course_new"))

      expect(keys).to include(:"page_#{staff_step.id}", :"page_#{draft_step.id}")
      expect(keys).not_to include(:"page_#{launched_step.id}")
    end

    it "leaves out pages that need a record to open: locked inputs, or update only" do
      course = create(:entity, customer: customer, name: "Course",
                               property_schema: [{ "name" => "Code", "name_slug" => "code", "html_type" => "text" }].to_json)
      enrolment = create(:entity, customer: customer, name: "Enrolment", property_schema: [
        { "name" => "Course", "name_slug" => "course", "html_type" => "select",
          "config" => { "options_source" => "entity_entries", "entity_id" => course.id.to_s, "label_field" => "code" } }
      ].to_json)
      locked = member_page(enrolment, form_settings: { "inputs" => [{ "field" => "course", "entity_id" => course.id.to_s }] })
      update_only = member_page(enrolment, form_settings: { "modes" => ["update"] })
      both = member_page(enrolment, form_settings: { "modes" => %w[create update] })

      expect(keys).to include(:"page_#{both.id}")
      expect(keys).not_to include(:"page_#{locked.id}", :"page_#{update_only.id}")
    end

    it "skips offline, trashed, admin-only, and public-only pages" do
      offline = create(:page, :for_member, customer: customer, name: "Draft")
      taken_offline = create(:page, :launched, :for_member, customer: customer, name: "Taken offline")
      taken_offline.take_offline!
      trashed = create(:page, :launched, :for_member, customer: customer, name: "Trashed")
      trashed.soft_delete
      admin_only = create(:page, :launched, customer: customer, name: "Admin only")
      public_only = create(:page, :launched, :public_only, customer: customer, name: "Public only")
      kept = create(:page, :launched, :for_member, customer: customer, name: "Kept")

      expect(keys).to include(:"page_#{kept.id}")
      expect(keys).not_to include(
        :"page_#{offline.id}",
        :"page_#{taken_offline.id}",
        :"page_#{trashed.id}",
        :"page_#{admin_only.id}",
        :"page_#{public_only.id}"
      )
    end

    it "lists only the resolver's choice when a tenant page and a shared page share an action key" do
      shared = create(:page, :shared, :launched, :member_only, name: "Shared Enroll", action_key: "enroll")
      tenant = create(:page, :launched, :member_only, customer: customer, name: "Tenant Enroll", action_key: "enroll")
      chosen = ::Pages::ActionResolver.page_for(
        customer_id: customer.id, action_key: "enroll", audience: "member"
      )

      expect(chosen).to eq(tenant)
      expect(keys).to include(:"page_#{tenant.id}")
      expect(keys).not_to include(:"page_#{shared.id}")
    end

    it "reads a shared page's form settings from this tenant's override, loading the overrides in one query" do
      edited = create(:page, :shared, :launched, :member_only, name: "Shared edit")
      kept = create(:page, :shared, :launched, :member_only, name: "Shared form")
      override!(edited, "modes" => ["update"])
      override!(kept, "modes" => %w[create update])
      head_queries = []
      count = ->(*, payload) { head_queries << payload[:sql] if payload[:sql].include?("page_customer_heads") }

      listed = ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
        Current.set(customer: customer) { described_class.new(customer: customer).surfaces.map(&:key) }
      end

      expect(listed).to include(:"page_#{kept.id}")
      expect(listed).not_to include(:"page_#{edited.id}")
      expect(head_queries.size).to eq(1)
    end

    it "ignores another tenant's launched member page" do
      foreign = create(:page, :launched, :for_member, customer: create(:customer), name: "Foreign")

      expect(keys).not_to include(:"page_#{foreign.id}")
    end

    def override!(page, form_settings)
      Current.set(customer: customer) do
        record = Page.find(page.id)
        record.configuration = record.configuration_json.merge("form_settings" => form_settings).to_json
        record.save!
      end
      expect(PageCustomerHead.exists?(page_id: page.id, customer_id: customer.id)).to be(true)
    end

    def member_page(entity, form_settings:)
      Current.set(customer: customer) do
        create(:page, :launched, :member_only, customer: customer, entity: entity, configuration: {
          "form_settings" => form_settings, "metadata" => { "entity_id" => entity.id, "entity_name" => entity.name },
          "pages" => [{ "id" => "page_1", "fields" => [] }]
        }.to_json)
      end
    end
  end
end
