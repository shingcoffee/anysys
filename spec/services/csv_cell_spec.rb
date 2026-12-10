# frozen_string_literal: true

require "rails_helper"

RSpec.describe CsvCell do
  it "prefixes formula-leading text, including after whitespace or a BOM" do
    ["=1+1", "+1", "-1", "@SUM(A1)", "  =cmd", "\uFEFF=x", "\tx", "\rx", "\nx"].each do |text|
      expect(described_class.safe(text)).to eq("'#{text}")
    end
  end

  it "leaves ordinary text, numbers, blanks and timestamps intact" do
    time = Time.zone.parse("2026-12-10 05:00:00")
    expect(described_class.safe("Hello")).to eq("Hello")
    expect(described_class.safe("a=b")).to eq("a=b")
    expect(described_class.safe(-5)).to eq(-5)
    expect(described_class.safe(nil)).to be_nil
    expect(described_class.safe(time)).to eq(time.iso8601)
  end
end
