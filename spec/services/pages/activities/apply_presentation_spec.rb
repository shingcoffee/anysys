# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pages::Activities::ApplyPresentation do
  let(:customer) { create(:customer) }
  let(:page) do
    create(:page, customer: customer, configuration_json: {
      "pages" => [{ "id" => "page_1", "fields" => [
        { "id" => "f1", "property_slug" => "email", "html_type" => "email", "label" => "Email", "placeholder" => "old" }
      ] }],
      "presentation" => { "skeleton" => "classic", "title" => "Keep me" }
    })
  end

  it "merges provided keys over the stored presentation and saves a version" do
    skeleton = create(:page_skeleton)

    result = described_class.call(page: page, presentation: { "eyebrow" => "Welcome", "page_skeleton" => skeleton.key })

    expect(result.ok).to be(true)
    expect(page.reload.configuration_json["presentation"]).to include(
      "skeleton" => "classic", "title" => "Keep me", "eyebrow" => "Welcome", "page_skeleton" => skeleton.key
    )
  end

  it "applies per-field copy only when fields are given" do
    described_class.call(page: page, presentation: {}, fields: [{ "field" => "email", "placeholder" => "you@example.org" }])
    expect(page.reload.configuration_json.dig("pages", 0, "fields", 0, "placeholder")).to eq("you@example.org")

    described_class.call(page: page, presentation: { "title" => "Next" })
    expect(page.reload.configuration_json.dig("pages", 0, "fields", 0, "placeholder")).to eq("you@example.org")
  end

  it "keeps saving a page that names a skeleton archived after it was chosen" do
    skeleton = create(:page_skeleton)
    described_class.call(page: page, presentation: { "page_skeleton" => skeleton.key })
    skeleton.update!(archived: true)

    result = described_class.call(page: page, presentation: { "title" => "Still saves" })

    expect(result.ok).to be(true)
    expect(page.reload.configuration_json["presentation"]).to include("title" => "Still saves", "page_skeleton" => skeleton.key)
  end

  it "refuses an unknown page skeleton without saving" do
    result = described_class.call(page: page, presentation: { "page_skeleton" => "no_such_style" })

    expect(result.ok).to be(false)
    expect(result.errors).to include(I18n.t("page_skeletons.errors.page_skeleton"))
    expect(page.reload.configuration_json["presentation"]).not_to have_key("page_skeleton")
  end
end
