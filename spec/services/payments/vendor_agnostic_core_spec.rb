# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Payments vendor-agnostic core" do
  it "does not quote a registered gateway key outside vendor files" do
    keys = Payments::Gateways.keys.map(&:to_s)
    quoted = /['"](?:#{keys.map { |key| Regexp.escape(key) }.join("|")})['"]/
    failures = Dir[Rails.root.join("app/services/payments/**/*.rb")].flat_map do |path|
      next [] if path.include?("/app/services/payments/gateways/")

      File.readlines(path).each_with_index.filter_map do |line, index|
        next unless line.match?(quoted)

        "#{path}:#{index + 1}: #{line.strip}"
      end
    end

    expect(failures).to eq([])
  end
end
