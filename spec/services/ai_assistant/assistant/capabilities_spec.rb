# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Assistant::Capabilities do
  let(:customer) { create(:customer) }

  it "gives the platform owner the builder and every tool" do
    capabilities = described_class.for(find_or_create_platform_owner)

    expect(capabilities.builder?).to be(true)
    %w[list_catalog generate_page create_entity set_page_processing start_subsystem_build].each do |tool|
      expect(capabilities.tool?(tool)).to be(true)
    end
  end

  it "gives a customer admin the sub-system build only" do
    capabilities = described_class.for(create(:user, :admin, customer: customer))

    expect(capabilities.builder?).to be(false)
    expect(capabilities.tool?("start_subsystem_build")).to be(true)
    expect(capabilities.tool?(:start_subsystem_build)).to be(true)
    %w[list_catalog generate_page verify_artifact create_domain create_entity update_entity get_entity
       set_page_processing set_page_presentation set_domain_skeleton].each do |tool|
      expect(capabilities.tool?(tool)).to be(false)
    end
  end

  it "does not count an admin of the platform customer as the owner" do
    expect(described_class.for(create(:user, :admin, customer: ensure_platform_customer)).builder?).to be(false)
  end

  it "treats a missing user as a customer admin" do
    capabilities = described_class.for(nil)

    expect(capabilities.builder?).to be(false)
    expect(capabilities.tool?("create_entity")).to be(false)
  end
end
