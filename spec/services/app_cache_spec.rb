# frozen_string_literal: true

require "rails_helper"

RSpec.describe AppCache, :app_cache do
  it "computes once and serves the stored value until expired" do
    calls = 0
    read = -> { described_class.platform.fetch("demo") { calls += 1 } }

    expect([read.call, read.call]).to eq([1, 1])
    described_class.platform.expire("demo")
    expect(read.call).to eq(2)
  end

  it "stores platform and customer entries under separate prefixes" do
    described_class.platform.fetch("demo") { "platform" }
    described_class.customer(12345678).fetch("demo") { "first" }
    described_class.customer(23456789).fetch("demo") { "second" }

    expect(Rails.cache.read("app_cache/v1/platform/demo")).to eq("platform")
    expect(Rails.cache.read("app_cache/v1/customer/12345678/demo")).to eq("first")
    expect(Rails.cache.read("app_cache/v1/customer/23456789/demo")).to eq("second")
  end

  it "never answers one customer's read with another customer's entry" do
    described_class.customer(12345678).fetch("demo") { "first" }

    expect(described_class.customer(23456789).fetch("demo") { "second" }).to eq("second")
    expect(described_class.platform.fetch("demo") { "platform" }).to eq("platform")
  end

  it "expires only the named customer's entry" do
    described_class.customer(12345678).fetch("demo") { "first" }
    described_class.customer(23456789).fetch("demo") { "second" }
    described_class.platform.fetch("demo") { "platform" }

    described_class.customer(12345678).expire("demo")

    expect(described_class.customer(12345678).fetch("demo") { "fresh" }).to eq("fresh")
    expect(described_class.customer(23456789).fetch("demo") { "fresh" }).to eq("second")
    expect(described_class.platform.fetch("demo") { "fresh" }).to eq("platform")
  end

  it "treats an integer and a string customer id as the same customer" do
    described_class.customer("12345678").fetch("demo") { "first" }

    expect(described_class.customer(12345678).fetch("demo") { "other" }).to eq("first")
  end

  it "refuses a blank or malformed customer id instead of sharing an entry" do
    [nil, "", " ", "abc", "0", "-1", "12 34", 1.5].each do |bad|
      expect { described_class.customer(bad) }.to raise_error(ArgumentError, /customer id/)
    end
  end

  it "bounds entries by the TTL" do
    described_class.platform.fetch("demo") { "value" }

    travel(AppCache::TTL + 1.second) do
      expect(described_class.platform.fetch("demo") { "fresh" }).to eq("fresh")
    end
  end

  it "recomputes every read under the test environment's null store" do
    Rails.cache = ActiveSupport::Cache::NullStore.new
    calls = 0
    2.times { described_class.customer(12345678).fetch("demo") { calls += 1 } }
    expect(calls).to eq(2)
  end
end

RSpec.describe AppCacheExpiry do
  it "requires the including model to say what it expires" do
    model = Class.new(ApplicationRecord) do
      self.table_name = "page_skeletons"
      include AppCacheExpiry

      def self.name = "ExpiryWithoutKeys"
    end

    expect { model.new.expire_app_cache }.to raise_error(NotImplementedError, /ExpiryWithoutKeys/)
  end

  it "expires after a save, again after commit, and after a rollback", :app_cache do
    expirations = 0
    allow(PageSkeleton).to receive(:expire_styles).and_wrap_original do |original|
      expirations += 1
      original.call
    end

    skeleton = create(:page_skeleton)
    expect(expirations).to eq(2)

    expirations = 0
    PageSkeleton.transaction do
      skeleton.update!(name: "Renamed")
      raise ActiveRecord::Rollback
    end
    expect(expirations).to eq(2)
  end
end
