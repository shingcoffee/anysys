# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Assistant::Prompt::Sections::HelpGuides do
  let(:customer) { create(:customer) }
  let(:conversation) { create(:ai_assistant_conversation, customer: customer) }
  let(:context) { AiAssistant::Assistant::Prompt::Context.new(conversation: conversation, mode: :entity) }

  def render = described_class.new(context).render

  it "lists each guide's English and Chinese paths at this tenant's help URL" do
    content = render

    expect(content).to start_with("## Help guides")
    expect(content).to include("- **Add and manage users** — ")
    expect(content).to include("  English: `/#{customer.id}/admin/help/docs/users?locale=en`")
    expect(content).to include("`/#{customer.id}/admin/help/docs/users?locale=zh-CN`")
    expect(content).to include("Guides home: English `/#{customer.id}/admin/help/docs?locale=en`")
  end

  it "covers every guide but the help home page" do
    content = render

    (CustomerDocs::Catalog.slugs - [CustomerDocs::Catalog::HOME_SLUG]).each do |slug|
      expect(content).to include("/#{customer.id}/admin/help/docs/#{slug}?locale=en")
    end
    expect(content).not_to include("/admin/help/docs/#{CustomerDocs::Catalog::HOME_SLUG}?")
  end

  it "is identical in every locale, because the prompt is a contract and not user copy" do
    english = I18n.with_locale(:en) { render }

    expect(I18n.with_locale(:"zh-CN") { render }).to eq(english)
  end

  it "drops the section when there are no guides" do
    allow(context).to receive(:help_guides).and_return({ "en" => [], "zh-CN" => [] })

    expect(render).to be_nil
  end
end
