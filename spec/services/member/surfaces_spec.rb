# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::Surfaces do
  let_it_be(:customer) { create(:customer) }

  let(:test_surface) do
    Member::Surface.new(
      key:   :test_widget,
      label: "Widgets",
      icon:  :sparkles,
      default_position: 50,
      enabled_for: ->(_u) { true },
      index: Member::Surface::Index.new(
        title: "Widgets", scope: ->(_u) { [] },
        columns: [{ key: :x, label: "X", value: ->(r) { r } }],
        empty_state: { headline: "x", body: "y", icon: :z },
        per_page: 20
      ),
      detail: Member::Surface::Detail.new(
        title: ->(_r) { "T" },
        sections: [{ key: :primary, rows: [{ key: :x, label: "X", value: ->(_r) { "v" } }] }]
      )
    )
  end

  let(:test_source) do
    surface = test_surface
    Class.new(Member::SurfaceSource) do
      define_singleton_method(:key)      { :test_src }
      define_singleton_method(:name)     { "Test"     }
      define_singleton_method(:position) { 99         }
      define_method(:surfaces) { [surface] }
    end
  end

  before do
    Member::Surfaces::SourceRegistry.reset!
    Member::Surfaces::SourceRegistry.register(test_source)
  end

  after { Member::Surfaces::SourceRegistry.reset! }

  describe ".sources / .source_for" do
    it "exposes registered sources sorted by position" do
      expect(described_class.sources).to include(test_source)
    end

    it "looks up by key" do
      expect(described_class.source_for(:test_src)).to eq(test_source)
      expect(described_class.source_for(:nope)).to be_nil
    end
  end

  describe ".for(customer:)" do
    it "returns one EffectiveSurface per descriptor with source_key set" do
      effectives = described_class.for(customer: customer)
      eff = effectives.find { |e| e.key == :test_widget }
      expect(eff).to be_a(Member::EffectiveSurface)
      expect(eff.source_key).to eq(:test_src)
    end

    it "uses the descriptor default_position when no setting exists" do
      eff = described_class.for(customer: customer).find { |e| e.key == :test_widget }
      expect(eff.position).to eq(50)
    end

    it "orders by position, keeping the registry order for a tie" do
      tied = Array.new(12) { |i| test_surface.dup.tap { |surface| surface.key = :"tied_#{i}" } }
      ahead = test_surface.dup.tap { |surface| surface.key = :ahead; surface.default_position = 10 }
      source = Class.new(Member::SurfaceSource) do
        define_singleton_method(:key)      { :tied_src }
        define_singleton_method(:name)     { "Tied" }
        define_singleton_method(:position) { 100 }
        define_method(:surfaces) { tied }
      end
      first = Class.new(Member::SurfaceSource) do
        define_singleton_method(:key)      { :first_src }
        define_singleton_method(:name)     { "First" }
        define_singleton_method(:position) { 1 }
        define_method(:surfaces) { [ahead] }
      end
      Member::Surfaces::SourceRegistry.register(source)
      Member::Surfaces::SourceRegistry.register(first)

      keys = described_class.for(customer: customer).map(&:key)

      expect(keys).to eq([:ahead, :test_widget, *tied.map(&:key)])
    end

    it "honors stored SurfaceSetting overrides" do
      setting = Member::SurfaceSetting.create!(
        customer: customer, surface_key: "test_widget", source_key: "test_src", position: 7
      )
      setting.write_overlay(label: "Renamed")
      setting.save!

      eff = described_class.for(customer: customer).find { |e| e.key == :test_widget }
      expect(eff.label).to eq("Renamed")
      expect(eff.position).to eq(7)
    end

    it "serves cached read-only overrides per customer and refreshes them on save", :app_cache do
      other = create(:customer)
      setting = Member::SurfaceSetting.create!(customer: customer, surface_key: "test_widget", source_key: "test_src", position: 7)
      label = ->(tenant) { described_class.fetch(:test_widget, customer: tenant).label }

      expect([label.call(customer), label.call(other)]).to eq(%w[Widgets Widgets])
      expect(count_queries { label.call(customer) }).to eq(0)
      expect(Member::SurfaceSetting.cached_for_customer(customer.id)).to all(be_readonly)

      setting.write_overlay(label: "Renamed")
      setting.save!
      expect([label.call(customer), label.call(other)]).to eq(%w[Renamed Widgets])

      setting.destroy!
      expect(label.call(customer)).to eq("Widgets")
    end
  end

  describe ".fetch" do
    it "returns the EffectiveSurface for a known key" do
      expect(described_class.fetch(:test_widget, customer: customer).key).to eq(:test_widget)
    end

    it "raises ActiveRecord::RecordNotFound on unknown keys" do
      expect { described_class.fetch(:nope, customer: customer) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe ".surfaces_in(source_key:, customer:)" do
    it "filters effectives by source_key" do
      effectives = described_class.surfaces_in(source_key: :test_src, customer: customer)
      expect(effectives.map(&:key)).to eq([:test_widget])
    end

    it "returns [] when source_key is unknown" do
      expect(described_class.surfaces_in(source_key: :phantom, customer: customer)).to eq([])
    end
  end

  describe ".linking_to(path_seg, customer:)" do
    it "returns link entries opening that path, and skips descriptors without a path" do
      link = Member::Sources::BuiltinSurface.new(key: :page_7, label: "Form", icon: :document_text,
                                                 path_seg: "pages/7", default_position: 110, default_enabled: true)
      other = link.dup.tap { |surface| surface.key = :page_8; surface.path_seg = "pages/8" }
      source = Class.new(Member::SurfaceSource) do
        define_singleton_method(:key)  { :link_src }
        define_singleton_method(:name) { "Links" }
        define_method(:surfaces) { [link, other] }
      end
      Member::Surfaces::SourceRegistry.register(source)

      expect(described_class.linking_to("pages/7", customer: customer).map(&:key)).to eq([:page_7])
      expect(described_class.linking_to("pages/9", customer: customer)).to eq([])
    end
  end
end
