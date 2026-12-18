# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Maintenance::Platform::AiAssistant::ProviderListComponent, type: :component do
  let(:rows) do
    {
      "cursor" => build(:ai_assistant_provider_settings, provider: "cursor", api_key: "cur", config: "{}",
                                                          transcribe_active: false, generation_active: true,
                                                          last_health_check_status: "ok"),
      "aws_bedrock" => build(:ai_assistant_provider_settings, provider: "aws_bedrock", api_key: "key", config: "{}",
                                                               transcribe_active: true, generation_active: false,
                                                               last_health_check_status: "unreachable")
    }
  end
  let(:entries) do
    Admin::Maintenance::Platform::AiAssistant::ProviderEntry.build_all(
      %w[aliyun aws_bedrock cursor].map { AiAssistant::Providers.for(_1) }, rows
    )
  end

  before do
    render_inline(described_class.new(entries: entries, selected_key: "aws_bedrock",
                                      path_for: ->(key) { "/settings?provider=#{key}" }))
  end

  def sidebar = page.find("[data-provider-list-sidebar]")

  it "links every provider to its panel" do
    %w[aliyun aws_bedrock cursor].each do |key|
      expect(sidebar).to have_css("a[href='/settings?provider=#{key}'][data-provider-item='#{key}']")
    end
  end

  it "marks the selected provider as the current page" do
    expect(sidebar).to have_css("a[aria-current='page']", count: 1)
    expect(sidebar).to have_css("a[aria-current='page'][data-provider-item='aws_bedrock']", text: "AWS Bedrock")
  end

  it "shows each provider's status" do
    expect(sidebar.find("[data-provider-item='cursor']")).to have_text(
      I18n.t("ai_assistant.platform_settings.provider_status.connected")
    )
    expect(sidebar.find("[data-provider-item='aws_bedrock']")).to have_text(
      I18n.t("ai_assistant.platform_settings.provider_status.attention")
    )
    expect(sidebar.find("[data-provider-item='aliyun']")).to have_text(
      I18n.t("ai_assistant.platform_settings.provider_status.not_set_up")
    )
    expect(sidebar).to have_css("[data-provider-item='cursor'] .bg-success")
    expect(sidebar).to have_css("[data-provider-item='aws_bedrock'] .bg-danger")
  end

  it "tags the providers holding a platform job" do
    expect(sidebar.find("[data-provider-item='cursor']")).to have_css(
      "[data-provider-job='generation']", text: I18n.t("ai_assistant.platform_settings.jobs.generation_tag")
    )
    expect(sidebar.find("[data-provider-item='aws_bedrock']")).to have_css(
      "[data-provider-job='transcribe']", text: I18n.t("ai_assistant.platform_settings.jobs.transcribe_tag")
    )
    expect(sidebar.find("[data-provider-item='aliyun']")).not_to have_css("[data-provider-job]")
  end

  it "collapses to the selected provider on small screens" do
    compact = page.find("details[data-provider-list-compact]")

    expect(compact.find("summary")).to have_text("AWS Bedrock")
    expect(compact.find("summary")).to have_text(I18n.t("ai_assistant.platform_settings.provider_status.attention"))
    expect(compact).to have_css("a[data-provider-item]", count: 3, visible: :all)
  end

  it "labels the navigation" do
    expect(page).to have_css("nav[aria-label='#{I18n.t("ai_assistant.platform_settings.nav_label")}']")
  end
end
