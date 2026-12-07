# frozen_string_literal: true

require "rails_helper"

RSpec.describe LazyDefinition do
  def count_sqls
    sqls = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      next if payload[:name].to_s.in?(%w[SCHEMA TRANSACTION]) || payload[:cached]

      sqls << payload[:sql].to_s
    end
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    end
    sqls
  end

  def count_queries(&block) = count_sqls(&block).size

  def definition_sql?(sql, tables)
    tables.any? { |table| sql.match?(/\b#{Regexp.escape(table)}\b/i) }
  end

  around do |example|
    previous_customer = Current.customer
    previous_mode = Current.shared_resources_mode
    example.run
  ensure
    Current.customer = previous_customer
    Current.shared_resources_mode = previous_mode
  end

  shared_examples "lazy definition hydration" do |factory, reader, tables|
    let(:customer) { create(:customer) }
    let!(:records) { Array.new(5) { create(factory, customer: customer) } }
    let(:ids) { records.map(&:id) }
    let(:model) { records.first.class }
    let(:includes) { { current_version: :content } }

    before { Current.customer = customer }

    def load_records(record_ids, with_includes: true)
      scope = model.where(id: record_ids)
      scope = scope.includes(includes) if with_includes
      scope.to_a
    end

    it "issues a constant number of queries when reading the definition of N preloaded records" do
      one = count_queries { load_records(ids.take(1)).each { |record| record.public_send(reader) } }
      five = count_queries { load_records(ids).each { |record| record.public_send(reader) } }
      expect(five).to eq(one)
    end

    it "issues no version/content queries when reading only name" do
      loaded = nil
      load_queries = count_sqls { loaded = load_records(ids, with_includes: false) }
      expect(load_queries.count { |sql| definition_sql?(sql, tables) }).to eq(0)

      read_sqls = count_sqls { loaded.each(&:name) }
      expect(read_sqls).to eq([])
      expect(read_sqls.count { |sql| definition_sql?(sql, tables) }).to eq(0)
    end

    it "keeps an unrelated identity change across hydration" do
      record = model.find(ids.first)
      record.name = "New"
      record.public_send(reader)
      expect(record).to be_name_changed
      expect(record.name).to eq("New")
    end

    it "treats an un-hydrated record as unchanged for dirty queries" do
      record = model.find(ids.first)
      expect(record.changed?).to be(false)
      expect(record.public_send("#{reader}_changed?")).to be(false)
      expect(record.public_send("will_save_change_to_#{reader}?")).to be(false)
    end

    it "creates no new version on an identity-only save of an un-hydrated record" do
      record = model.find(ids.first)
      expect { record.update!(name: "Renamed") }.not_to change { record.public_send(model.versionable_options[:reflection]).count }
    end

    it "hydrates on dup so the copy carries the definition" do
      original = model.find(ids.first)
      expected = model.find(ids.first).public_send(reader)
      copy = original.dup
      expect(copy.public_send(reader)).to eq(expected)
    end

    it "refreshes the definition eagerly on reload" do
      record = model.find(ids.first)
      expect(record.instance_variable_get(:@lazy_definition_context)).to be_present
      expected = model.find(ids.first).public_send(reader)
      record.reload
      expect(record.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(record.public_send(reader)).to eq(expected)
    end
  end

  describe "Page" do
    it_behaves_like "lazy definition hydration", :page, :configuration,
                    %w[page_versions page_configuration_contents page_customer_heads]

    let(:customer) { create(:customer) }
    let(:page) { create(:page, customer: customer) }

    before { Current.customer = customer }

    it "keeps a write-before-read against the head payload" do
      loaded = Page.find(page.id)
      head = loaded.current_version.content.payload
      assigned = JSON.parse(head).tap { |config| config["metadata"]["note"] = "edited" }.to_json
      loaded.configuration = assigned
      expect(loaded).to be_configuration_changed
      expect(loaded.configuration_was).to eq(head)
      expect(loaded.configuration).to eq(assigned)
      expect(loaded[:configuration]).to eq(assigned)
    end

    it "hydrates through write_attribute / []= before storing" do
      loaded = Page.find(page.id)
      head = loaded.current_version.content.payload
      assigned = JSON.parse(head).tap { |config| config["metadata"]["note"] = "via-index" }.to_json
      loaded[:configuration] = assigned
      expect(loaded).to be_configuration_changed
      expect(loaded.configuration_was).to eq(head)
    end

    def create_shared_page
      Current.set(customer: nil, shared_resources_mode: true) { create(:page, :shared) }
    end

    it "pins the find-time customer override after Current.customer changes" do
      shared = create_shared_page
      Current.with_customer(customer) do
        loaded = Page.find(shared.id)
        config = JSON.parse(loaded.configuration)
        config["metadata"]["note"] = "A override"
        loaded.configuration = config.to_json
        loaded.save!
      end
      other = create(:customer)
      pinned = Current.with_customer(customer) { Page.find(shared.id) }
      Current.with_customer(other) do
        expect(JSON.parse(pinned.configuration).dig("metadata", "note")).to eq("A override")
      end
      Current.with_customer(other) do
        expect(JSON.parse(Page.find(shared.id).configuration).dig("metadata", "note")).to be_nil
      end
    end

    it "pins Shared Resources mode so a later tenant context still sees the global default" do
      shared = create_shared_page
      Current.with_customer(customer) do
        loaded = Page.find(shared.id)
        config = JSON.parse(loaded.configuration)
        config["metadata"]["note"] = "A override"
        loaded.configuration = config.to_json
        loaded.save!
      end
      global = Current.set(customer: customer, shared_resources_mode: true) { Page.find(shared.id) }
      Current.set(customer: customer, shared_resources_mode: false) do
        expect(JSON.parse(global.configuration).dig("metadata", "note")).to be_nil
        expect(JSON.parse(Page.find(shared.id).configuration).dig("metadata", "note")).to eq("A override")
      end
    end

    it "refreshes eagerly on restore_as_new! and set_current_version!" do
      v1 = page.current_version
      original = JSON.parse(page.configuration)
      config = original.dup
      config["metadata"] = config["metadata"].merge("note" => "v2")
      page.update!(configuration: config.to_json)

      loaded = Page.find(page.id)
      loaded.set_current_version!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(JSON.parse(loaded.configuration)).to eq(original)

      loaded.update!(configuration: config.to_json)
      loaded = Page.find(page.id)
      loaded.restore_as_new!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(JSON.parse(loaded.configuration)).to eq(original)
    end
  end

  describe "Flowchart" do
    it_behaves_like "lazy definition hydration", :flowchart, :configuration,
                    %w[flowchart_versions flowchart_configuration_contents flowchart_customer_heads]

    let(:customer) { create(:customer) }

    before { Current.customer = customer }

    it "keeps a write-before-read against the head payload" do
      flowchart = create(:flowchart, customer: customer)
      loaded = Flowchart.find(flowchart.id)
      head = loaded.current_version.content.payload
      assigned = JSON.parse(head).tap { |config| config["metadata"]["note"] = "edited" }.to_json
      loaded.configuration = assigned
      expect(loaded).to be_configuration_changed
      expect(loaded.configuration_was).to eq(head)
    end

    def create_shared_flowchart
      Current.set(customer: nil, shared_resources_mode: true) { create(:flowchart, :shared_type) }
    end

    it "pins the find-time customer override after Current.customer changes" do
      shared = create_shared_flowchart
      Current.with_customer(customer) do
        loaded = Flowchart.find(shared.id)
        config = JSON.parse(loaded.configuration)
        config["metadata"] = (config["metadata"] || {}).merge("note" => "A override")
        loaded.configuration = config.to_json
        loaded.save!
      end
      other = create(:customer)
      pinned = Current.with_customer(customer) { Flowchart.find(shared.id) }
      Current.with_customer(other) do
        expect(JSON.parse(pinned.configuration).dig("metadata", "note")).to eq("A override")
        expect(JSON.parse(Flowchart.find(shared.id).configuration).dig("metadata", "note")).to be_nil
      end
    end

    it "pins Shared Resources mode so a later tenant context still sees the global default" do
      shared = create_shared_flowchart
      Current.with_customer(customer) do
        loaded = Flowchart.find(shared.id)
        config = JSON.parse(loaded.configuration)
        config["metadata"] = (config["metadata"] || {}).merge("note" => "A override")
        loaded.configuration = config.to_json
        loaded.save!
      end
      global = Current.set(customer: customer, shared_resources_mode: true) { Flowchart.find(shared.id) }
      Current.set(customer: customer, shared_resources_mode: false) do
        expect(JSON.parse(global.configuration).dig("metadata", "note")).to be_nil
      end
    end

    it "refreshes eagerly on restore_as_new! and set_current_version!" do
      flowchart = create(:flowchart, customer: customer)
      flowchart.launch!
      v1 = flowchart.current_version
      original = JSON.parse(flowchart.configuration)
      config = original.dup
      config["metadata"] = (config["metadata"] || {}).merge("note" => "v2")
      flowchart.update!(configuration: config.to_json)

      loaded = Flowchart.find(flowchart.id)
      loaded.set_current_version!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(JSON.parse(loaded.configuration)).to eq(original)

      loaded.update!(configuration: config.to_json)
      loaded = Flowchart.find(flowchart.id)
      loaded.restore_as_new!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(JSON.parse(loaded.configuration)).to eq(original)
    end
  end

  describe "Entity" do
    it_behaves_like "lazy definition hydration", :entity, :description,
                    %w[entity_versions entity_definition_contents entity_customer_heads]

    let(:customer) { create(:customer) }

    before { Current.customer = customer }

    it "keeps a write-before-read against the head payload" do
      entity = create(:entity, customer: customer, description: "head copy")
      loaded = Entity.find(entity.id)
      head = JSON.parse(loaded.current_version.content.payload).fetch("description")
      loaded.description = "edited"
      expect(loaded).to be_description_changed
      expect(loaded.description_was).to eq(head)
      expect(loaded.description).to eq("edited")
    end

    def create_shared_entity
      Current.set(customer: nil, shared_resources_mode: true) do
        create(:entity, :shared, description: "global v1")
      end
    end

    it "pins the find-time customer override after Current.customer changes" do
      shared = create_shared_entity
      Current.with_customer(customer) do
        loaded = Entity.find(shared.id)
        loaded.description = "A override"
        loaded.save!
      end
      other = create(:customer)
      pinned = Current.with_customer(customer) { Entity.find(shared.id) }
      Current.with_customer(other) do
        expect(pinned.description).to eq("A override")
        expect(Entity.find(shared.id).description).to eq("global v1")
      end
    end

    it "pins Shared Resources mode so a later tenant context still sees the global default" do
      shared = create_shared_entity
      Current.with_customer(customer) do
        loaded = Entity.find(shared.id)
        loaded.description = "A override"
        loaded.save!
      end
      global = Current.set(customer: customer, shared_resources_mode: true) { Entity.find(shared.id) }
      Current.set(customer: customer, shared_resources_mode: false) do
        expect(global.description).to eq("global v1")
        expect(Entity.find(shared.id).description).to eq("A override")
      end
    end

    it "refreshes eagerly on restore_as_new! and set_current_version!" do
      entity = create(:entity, customer: customer, description: "v1")
      v1 = entity.current_version
      entity.update!(description: "v2")

      loaded = Entity.find(entity.id)
      loaded.set_current_version!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(loaded.description).to eq("v1")

      loaded.update!(description: "v2")
      loaded = Entity.find(entity.id)
      loaded.restore_as_new!(v1)
      expect(loaded.instance_variable_get(:@lazy_definition_context)).to be_nil
      expect(loaded.description).to eq("v1")
    end
  end
end
