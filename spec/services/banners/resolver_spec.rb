# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::Resolver do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:now) { Time.zone.parse("2026-12-15 12:00:00") }
  let(:context) { Banners::Context.new(user: admin, customer: customer, now: now) }

  def message(key:, severity: :info, dismissal: nil, source: :stub)
    Banners::Message.new(key: key, source: source, severity: severity, body: key, dismissal: dismissal)
  end

  def dismissible(key, severity = :info)
    message(key: key, severity: severity, dismissal: Banners::Dismissal.new(label: "Hide"))
  end

  def sticky(key, severity = :info)
    message(key: key, severity: severity)
  end

  def stub_source(key:, position:, rows: [])
    source = double("source-#{key}", key: key, position: position)
    allow(source).to receive(:messages).with(context).and_return(rows)
    source
  end

  it "returns [] when there is no viewer" do
    expect(described_class.call(Banners::Context.new(user: nil, customer: customer))).to eq([])
    expect(described_class.call(Banners::Context.new(user: admin, customer: nil))).to eq([])
  end

  it "orders by severity across sources, then by source position" do
    later = stub_source(
      key: :later, position: 20,
      rows: [ sticky("later-critical", :critical), sticky("later-info", :info) ]
    )
    earlier = stub_source(
      key: :earlier, position: 10,
      rows: [ sticky("earlier-warning", :warning), sticky("earlier-info", :info) ]
    )
    allow(Banners::Sources).to receive(:all).and_return([ later, earlier ])

    expect(described_class.call(context).map(&:key)).to eq(
      %w[later-critical earlier-warning earlier-info later-info]
    )
  end

  it "filters dismissed dismissible messages and lets an expired TTL reappear" do
    create(:banner_dismissal, customer: customer, user: admin, banner_key: "src-hidden", expires_at: nil)
    create(:banner_dismissal, customer: customer, user: admin, banner_key: "src-expired", expires_at: now)
    source = stub_source(
      key: :src, position: 10,
      rows: [
        dismissible("src-hidden"),
        dismissible("src-expired"),
        dismissible("src-shown"),
        sticky("src-sticky")
      ]
    )
    allow(Banners::Sources).to receive(:all).and_return([ source ])

    expect(described_class.collect(context).map(&:key)).to eq(%w[src-expired src-shown src-sticky])
  end

  it "keeps every non-dismissible message even past MAX_VISIBLE" do
    source = stub_source(
      key: :src, position: 10,
      rows: [
        dismissible("d1", :critical),
        sticky("s1", :warning),
        sticky("s2", :warning),
        sticky("s3", :info),
        sticky("s4", :promotion)
      ]
    )
    allow(Banners::Sources).to receive(:all).and_return([ source ])

    expect(described_class.call(context).map(&:key)).to eq(%w[s1 s2 s3 s4])
  end

  it "fills remaining slots with dismissible messages up to MAX_VISIBLE" do
    source = stub_source(
      key: :src, position: 10,
      rows: [
        sticky("s1", :info),
        dismissible("d1", :critical),
        dismissible("d2", :warning),
        dismissible("d3", :info),
        dismissible("d4", :promotion)
      ]
    )
    allow(Banners::Sources).to receive(:all).and_return([ source ])

    expect(described_class.call(context).map(&:key)).to eq(%w[d1 d2 s1])
  end

  describe "a failing source" do
    let(:broken) { double(key: :broken, position: 5) }

    before do
      allow(broken).to receive(:messages).and_raise(RuntimeError, "boom")
      ok = stub_source(key: :ok, position: 10, rows: [ sticky("ok-one") ])
      allow(Banners::Sources).to receive(:all).and_return([ broken, ok ])
      allow(Rails.error).to receive(:report)
    end

    it "is reported and skipped outside test so the others still render" do
      allow(Rails.env).to receive(:test?).and_return(false)

      expect(described_class.call(context).map(&:key)).to eq(%w[ok-one])
      expect(Rails.error).to have_received(:report).with(
        an_instance_of(RuntimeError), handled: true, context: { banner_source: :broken }
      )
    end

    it "raises in test so the regression fails loudly" do
      expect { described_class.call(context) }.to raise_error(RuntimeError, "boom")
    end
  end
end
