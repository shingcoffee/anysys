# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Result, ".invalid" do
  let(:form) { double("form", errors: double("errors", messages: { provider: ["is unavailable"] })) }

  it "builds an invalid result carrying the form's error messages" do
    result = described_class.invalid(:provider_unavailable, form: form, invoice: :invoice)

    expect(result).to have_attributes(status: :invalid, reason: :provider_unavailable, form: form, invoice: :invoice,
                                      errors: { provider: ["is unavailable"] })
  end

  it "lets explicit errors win over the form's" do
    expect(described_class.invalid(:validation_failed, form: form, errors: { base: ["x"] }).errors).to eq(base: ["x"])
  end

  it "defaults to no reason, form or errors" do
    expect(described_class.invalid).to have_attributes(status: :invalid, reason: nil, form: nil, errors: {})
  end
end
