# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Assistant::Prompt::Context do
  subject(:context) { described_class.new(conversation: conversation.reload, mode: :entity) }

  let(:customer) { create(:customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer) }

  describe "#website_enabled?" do
    it "is false when the Website module is off for the tenant" do
      expect(context.website_enabled?).to be(false)
    end

    it "is true when the Website module is on for the tenant" do
      enable_module!("website", customer)

      expect(context.website_enabled?).to be(true)
    end

    it "does not see another tenant's module" do
      enable_module!("website", create(:customer))

      expect(context.website_enabled?).to be(false)
    end
  end

  describe "#website and #website_pages" do
    it "are nil and empty when the tenant has no website yet" do
      expect(context.website).to be_nil
      expect(context.website_pages).to eq([])
    end

    it "lists the tenant's pages in navigation order" do
      website = create(:website, customer: customer)
      second = create(:website_page, website: website, position: 2, title: "Contact")
      first = create(:website_page, :home, website: website, position: 1)

      expect(context.website).to eq(website)
      expect(context.website_pages).to eq([first, second])
    end

    it "never reaches another tenant's website" do
      other = create(:website, customer: create(:customer))
      create(:website_page, website: other)

      expect(context.website).to be_nil
      expect(context.website_pages).to eq([])
    end
  end

  describe "#public_forms" do
    it "lists this tenant's launched public journeys in domain order" do
      second = create(:journey, :launched, customer: customer, name: "Enquire", key: "enquire",
                                           audience_admin: false, audience_public: true, position: 2)
      first = create(:journey, :launched, customer: customer, name: "Give a donation", key: "give_donation",
                                          audience_admin: false, audience_public: true, position: 1)
      create(:journey, customer: customer, name: "Draft", key: "draft", audience_admin: false, audience_public: true)
      create(:journey, :launched, customer: create(:customer), name: "Theirs", key: "theirs",
                                  audience_admin: false, audience_public: true)

      expect(context.public_forms).to eq([first, second])
    end
  end

  describe "#focused_website_page" do
    let(:website) { create(:website, customer: customer) }
    let(:page) { create(:website_page, website: website) }

    before { AiAssistant::Assistant::Artifact.assign_record!(conversation, record: page) }

    it "is the pinned website page when the module is on" do
      enable_module!("website", customer)

      expect(context.focused_website_page).to eq(page)
    end

    it "is nil once the module is turned off" do
      expect(context.focused_website_page).to be_nil
    end

    it "is never mistaken for a focused entity" do
      enable_module!("website", customer)

      expect(context.focused_entity).to be_nil
    end
  end

  it "has no focused website page when an entity is pinned" do
    enable_module!("website", customer)
    entity = create(:entity, customer: customer, name: "Employee")
    AiAssistant::Assistant::Artifact.assign_record!(conversation, record: entity)

    expect(context.focused_website_page).to be_nil
    expect(context.focused_entity).to eq(entity)
  end

  describe "#domain_catalog" do
    it "lists this tenant's domains and the non-bridge entities placed in each" do
      academics = create(:entity_domain, customer: customer, name: "Academics", color: "blue")
      create(:entity_domain, customer: create(:customer), name: "Foreign")
      course = create(:entity, customer: customer, name: "Course")
      create(:entity, customer: customer, name: "Orphan")
      EntityDomains::Memberships.place!(course, academics)

      expect(context.domain_catalog).to eq(
        [
          {
            "name" => "Academics",
            "description" => nil,
            "color" => "blue",
            "entities" => [{ "id" => course.id, "name" => "Course" }]
          }
        ]
      )
    end

    it "is empty when the tenant has no domains" do
      create(:entity_domain, customer: create(:customer), name: "Foreign")

      expect(context.domain_catalog).to eq([])
    end
  end

  describe "#entity_catalog" do
    let!(:course) { create(:entity, customer: customer, name: "Course") }
    let!(:room) { create(:entity, :with_name_status_schema, customer: customer, name: "Room") }
    let!(:lesson) do
      room_choice = { "name" => "Room", "name_slug" => "room", "html_type" => "select",
                      "config" => { "options_source" => "entity_entries", "entity_id" => room.id.to_s, "label_field" => "name" } }
      create(:entity, customer: customer, name: "Lesson", property_schema: [room_choice].to_json)
    end

    def scoped(ids) = described_class.new(conversation: conversation, mode: :flowchart, catalog_entity_ids: ids)

    it "lists every entity of the tenant when unscoped" do
      create(:entity, customer: create(:customer), name: "Foreign")

      expect(context.entity_catalog.pluck("name")).to contain_exactly("Course", "Lesson", "Room")
    end

    it "lists only the scoped entities and the ones they reference" do
      expect(scoped([lesson.id]).entity_catalog.pluck("name")).to eq(%w[Lesson Room])
      expect(scoped([course.id]).entity_catalog.pluck("name")).to eq(%w[Course])
    end

    it "never lists another tenant's entity" do
      foreign = create(:entity, customer: create(:customer), name: "Foreign")

      expect(scoped([foreign.id, course.id]).entity_catalog.pluck("name")).to eq(%w[Course])
    end
  end

  describe "scoped to one domain" do
    subject(:context) { described_class.new(conversation: conversation.reload, mode: :flowchart, domain_id: academics.id) }

    let(:owner) { find_or_create_platform_owner }
    let(:customer) { owner.customer }
    let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: owner) }
    let(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
    let(:facilities) { create(:entity_domain, customer: customer, name: "Facilities") }
    let!(:room) { place(create(:entity, :with_name_status_schema, customer: customer, name: "Room"), facilities) }
    let!(:course) { place(create(:entity, :with_name_status_schema, customer: customer, name: "Course"), academics) }
    let!(:lesson) do
      room_choice = { "name" => "Room", "name_slug" => "room", "html_type" => "select",
                      "config" => { "options_source" => "entity_entries", "entity_id" => room.id.to_s, "label_field" => "name" } }
      place(create(:entity, customer: customer, name: "Lesson", property_schema: [room_choice].to_json), academics)
    end

    def place(entity, domain)
      EntityDomains::Memberships.place!(entity, domain)
      entity
    end

    def processing(entity, name)
      create(:flowchart, customer: customer, name: name).tap do |flowchart|
        AiAssistant::Assistant::GeneratePage.call(entity: entity, customer: customer).page.update_column(:flowchart_id, flowchart.id)
      end
    end

    it "lists only that domain and its entities, never another domain's entity they reference" do
      scoped = described_class.new(conversation: conversation, mode: :flowchart, catalog_entity_ids: [lesson.id], domain_id: academics.id)

      expect(context.domain_catalog.pluck("name")).to eq(["Academics"])
      expect(context.entity_catalog.pluck("name")).to eq(%w[Course Lesson])
      expect(scoped.entity_catalog.pluck("name")).to eq(%w[Lesson])
    end

    it "lists only the flowcharts the domain's pages process their submissions with" do
      mine = processing(course, "Course processing")
      processing(room, "Room processing")
      create(:flowchart, customer: customer, name: "Loose")

      expect(context.flowchart_catalog.pluck("id")).to eq([mine.id])
    end

    it "keeps only the mentions of the domain's records" do
      create(:ai_assistant_message, conversation: conversation, customer: customer, role: "user", body: "Use @Course and @Room")

      expect(context.mentions.map(&:id)).to eq([course.id])
    end

    it "lists the whole workspace without a domain" do
      unscoped = described_class.new(conversation: conversation, mode: :flowchart)

      expect(unscoped.domain_catalog.pluck("name")).to contain_exactly("Academics", "Facilities")
      expect(unscoped.entity_catalog.pluck("name")).to contain_exactly("Course", "Lesson", "Room")
    end
  end

  describe "in chat, on the domain the conversation works on" do
    subject(:chat) { described_class.new(conversation: conversation.reload, mode: :entity) }

    # Entity mentions are part of the platform owner's builder chat.
    let(:admin) { find_or_create_platform_owner }
    let(:conversation) { create(:ai_assistant_conversation, customer: customer, user: admin) }
    let(:academics) { create(:entity_domain, customer: customer, name: "Academics") }
    let(:facilities) { create(:entity_domain, customer: customer, name: "Facilities") }
    let!(:course) { place(create(:entity, :with_name_status_schema, customer: customer, name: "Course"), academics) }
    let!(:room) { place(create(:entity, :with_name_status_schema, customer: customer, name: "Room"), facilities) }

    def place(entity, domain)
      EntityDomains::Memberships.place!(entity, domain)
      entity
    end

    def say(body) = create(:ai_assistant_message, conversation: conversation, customer: customer, role: "user", body: body)
    def catalog_text = AiAssistant::Assistant::Prompt::Sections::EntityCatalog.new(chat).render

    it "lists only the entities of a domain the admin names, and every other domain by name" do
      say("Add a waitlist to academics")

      expect(chat.working_domain).to eq(academics)
      expect(chat.entity_catalog.pluck("name")).to eq(["Course"])
      expect(chat.domain_catalog).to contain_exactly(
        a_hash_including("name" => "Academics", "entities" => [{ "id" => course.id, "name" => "Course" }]),
        satisfy { |row| row["name"] == "Facilities" && !row.key?("entities") }
      )
      expect(catalog_text).to include("works on the Academics domain", "the other domains are listed by name only")
      expect(catalog_text).not_to include('"Room"')
    end

    it "prefers the longest domain name the message contains" do
      bookings = create(:entity_domain, customer: customer, name: "Bookings")
      venue_bookings = create(:entity_domain, customer: customer, name: "Venue Bookings")
      say("Build the Venue Bookings sub-system")

      expect(chat.working_domain).to eq(venue_bookings)
      expect(chat.working_domain).not_to eq(bookings)
    end

    it "matches a domain name inside text without spaces between words" do
      chinese = create(:entity_domain, customer: customer, name: "教务")
      say("为教务系统增加候补名单")

      expect(chat.working_domain).to eq(chinese)
    end

    it "takes the domain of an entity the admin mentions, and keeps every mentioned entity listed" do
      say("Link @Room to @Course")

      expect(chat.working_domain).to eq(facilities)
      expect(chat.entity_catalog.pluck("name")).to contain_exactly("Room", "Course")
    end

    it "drops a pinned entity of another domain from the focus" do
      conversation.update!(artifact_kind: "entity", artifact_id: room.id)
      say("Add a phone field in Academics")

      expect(chat.working_domain).to eq(academics)
      expect(chat.focused_entity).to be_nil
    end

    it "falls back to the pinned entity's domain, then to the conversation's latest sub-system build" do
      say("Add a phone field")
      AiAssistant::SubsystemBuild.create!(customer_id: customer.id, conversation: conversation, user: admin, status: "finished",
                                          stage: "report", results: { "domain_id" => academics.id })

      expect(chat.working_domain).to eq(academics)

      conversation.update!(artifact_kind: "entity", artifact_id: room.id)
      pinned = described_class.new(conversation: conversation.reload, mode: :entity)
      expect(pinned.working_domain).to eq(facilities)
      expect(pinned.focused_entity).to eq(room)
    end

    it "lists the whole workspace when the conversation works on no domain" do
      say("What can you build for me?")

      expect(chat.working_domain).to be_nil
      expect(chat.entity_catalog.pluck("name")).to contain_exactly("Course", "Room")
      expect(chat.domain_catalog).to all(have_key("entities"))
      expect(catalog_text).not_to include("works on the")
    end
  end

  describe "#admin_only_builds?" do
    it "is true on a free plan" do
      expect(context.admin_only_builds?).to be(true)
    end

    it "is false on a paid plan" do
      create(:billing_subscription, customer: customer)

      expect(context.admin_only_builds?).to be(false)
    end
  end

  describe "#native_tools?" do
    it "is false when no generation vendor is assigned" do
      expect(context.native_tools?).to eq(false)
    end

    it "is true when the active generation vendor supports native tools" do
      create(:ai_assistant_provider_settings)

      expect(context.native_tools?).to eq(true)
    end
  end

  describe "#uploads" do
    it "is the conversation's upload set, built once" do
      message = create(:ai_assistant_message, conversation: conversation, customer: customer)
      Current.set(customer: customer) do
        message.images.attach(io: StringIO.new("\x89PNG\r\n\x1A\n"), filename: "shop.png", content_type: "image/png")
      end

      uploads = context.uploads

      expect(uploads).to be_a(Websites::Assistant::Uploads)
      expect(uploads.all.map(&:filename)).to eq(["shop.png"])
      expect(context.uploads).to be(uploads)
    end
  end

  describe "#pending_operation_proposal" do
    def invocation_for(convo, **overrides)
      create(
        :operation_invocation,
        :awaiting_confirmation,
        customer: convo.customer,
        user: convo.user,
        conversation_id: convo.id,
        operation: "update_entity",
        input: { "updates" => [{ "entity" => "Student" }] },
        **overrides
      )
    end

    def park!(convo: conversation, **proposal)
      create(
        :ai_assistant_message,
        :assistant,
        conversation: convo,
        customer: convo.customer,
        metadata: { "pending_confirmation" => proposal.stringify_keys }
      )
    end

    it "returns the operation and input of a live invocation on this conversation" do
      invocation = invocation_for(conversation)
      park!("kind" => "operation", "invocation_id" => invocation.id, "customer_id" => customer.id)

      proposal = context.pending_operation_proposal

      expect(proposal).to eq("operation" => "update_entity", "input" => invocation.input)
      expect(context.pending_operation_proposal).to be(proposal)
    end

    it "is nil for a flowchart proposal" do
      park!("kind" => "flowchart", "document" => { "intent" => "apply_flowchart" })

      expect(context.pending_operation_proposal).to be_nil
    end

    it "is nil when the invocation belongs to another conversation or tenant" do
      other_conversation = create(:ai_assistant_conversation, customer: customer)
      foreign_customer = create(:customer)
      foreign_user = create(:user, :admin, customer: foreign_customer)
      foreign_conversation = create(:ai_assistant_conversation, customer: foreign_customer, user: foreign_user)
      other_invocation = invocation_for(other_conversation)
      foreign_invocation = invocation_for(foreign_conversation)
      park!("kind" => "operation", "invocation_id" => other_invocation.id, "customer_id" => customer.id)
      park!("kind" => "operation", "invocation_id" => foreign_invocation.id, "customer_id" => foreign_customer.id)

      expect(context.pending_operation_proposal).to be_nil
    end

    it "is nil once the invocation is no longer awaiting confirmation" do
      invocation = invocation_for(conversation, status: "succeeded")
      park!("kind" => "operation", "invocation_id" => invocation.id, "customer_id" => customer.id)

      expect(context.pending_operation_proposal).to be_nil
    end
  end

  describe "#builder? and #tool?" do
    it "gives the platform owner the builder and every tool" do
      conversation.update!(user: find_or_create_platform_owner)

      expect(context.builder?).to be(true)
      expect(context.tool?("create_entity")).to be(true)
    end

    it "gives a customer admin the sub-system build only" do
      expect(context.builder?).to be(false)
      expect(context.tool?("start_subsystem_build")).to be(true)
      expect(context.tool?("create_entity")).to be(false)
      expect(context.tool?(:list_catalog)).to be(false)
    end
  end

  describe "#subsystems" do
    it "lists this tenant's domains by name and description only" do
      create(:entity_domain, customer: customer, name: "venues", description: "Court bookings")
      create(:entity_domain, customer: customer, name: "Academics", description: nil)
      create(:entity_domain, customer: create(:customer), name: "Theirs")

      expect(context.subsystems).to eq([
        { "name" => "Academics", "description" => nil },
        { "name" => "venues", "description" => "Court bookings" }
      ])
    end
  end

  describe "#help_guides" do
    it "lists every customer guide but the home page in both locales, at this tenant's paths" do
      guides = context.help_guides
      slugs = CustomerDocs::Catalog.slugs - [CustomerDocs::Catalog::HOME_SLUG]

      expect(guides.keys).to eq(%w[en zh-CN])
      expect(guides["en"].map(&:slug)).to eq(slugs)
      expect(guides["zh-CN"].map(&:slug)).to eq(slugs)
      expect(guides["en"].find { |guide| guide.slug == "users" }.path).to eq("/#{customer.id}/admin/help/docs/users?locale=en")
      expect(guides["zh-CN"].find { |guide| guide.slug == "users" }.path).to eq("/#{customer.id}/admin/help/docs/users?locale=zh-CN")
      expect(context.help_home_path("en")).to eq("/#{customer.id}/admin/help/docs?locale=en")
    end
  end
end
