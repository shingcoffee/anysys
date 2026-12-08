# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::PreviewSampleComponent, type: :component do
  it "renders the sample field mix" do
    render_inline(described_class.new(theme: { "primary_color" => "indigo" }))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.full_name"))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.email"))
    expect(page).to have_select(I18n.t("platform_page_skeletons.preview.sample.fields.role"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.plan"))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.notes"))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.start_date"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.terms"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.city"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.attachment"))
  end


  it "keeps only the first fields in compact mode" do
    render_inline(described_class.new(theme: {}, compact: true))
    expect(page).to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.full_name"))
    expect(page).to have_select(I18n.t("platform_page_skeletons.preview.sample.fields.role"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.plan"))
    expect(page).not_to have_field(I18n.t("platform_page_skeletons.preview.sample.fields.notes"))
    expect(page).not_to have_text(I18n.t("platform_page_skeletons.preview.sample.fields.attachment"))
  end
end
