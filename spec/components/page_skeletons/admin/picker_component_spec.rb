# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Admin::PickerComponent, type: :component do
  let(:platform_id) { Authentication::User::PLATFORM_CUSTOMER_ID }
  let!(:glass) do
    create(:page_skeleton, key: "picker_glass", name: "Picker Glass", description: "Frosted cards", category: "general", position: 1)
  end
  let!(:phone) { create(:page_skeleton, key: "picker_phone", name: "Picker Phone", category: "mobile", position: 2) }
  let(:blank_label) { I18n.t("platform_page_skeletons.domain.none") }

  def render_picker(selected:, skeletons: [glass, phone])
    render_inline(described_class.new(name: "entity_domain[page_skeleton_key]", selected: selected,
                                      skeletons: skeletons, blank_label: blank_label, id_prefix: "test-skeleton"))
  end

  def embed_path(key) = "/#{platform_id}/admin/maintenance/platform/page_skeletons/#{key}/preview?embed=1"

  it "renders a none radio plus one radio per skeleton carrying its preview urls and wording" do
    render_picker(selected: glass.key)

    expect(page).to have_css("[data-controller='page-skeleton-picker']")
    expect(page).to have_css("fieldset legend", text: I18n.t("platform_page_skeletons.domain.label"))
    expect(page).to have_css("input[type=radio][name='entity_domain[page_skeleton_key]']", count: 3)
    expect(page).to have_css("input#test-skeleton-option-none[value='']:not([checked])")
    expect(page).to have_css("input#test-skeleton-option-none[data-name='#{I18n.t("platform_page_skeletons.domain.picker.none_title")}']")

    option = page.find("input#test-skeleton-option-picker_glass", visible: :all)
    expect(option[:checked]).to be_present
    expect(option["data-name"]).to eq("Picker Glass")
    expect(option["data-description"]).to eq("Frosted cards")
    expect(option["data-preview-url"]).to eq(embed_path(glass.key))
    expect(option["data-full-url"]).to eq("/#{platform_id}/admin/maintenance/platform/page_skeletons/#{glass.key}/preview")

    expect(page).to have_css("label[data-category='general'][data-search-text^='picker glass picker_glass']")
    expect(page).to have_css("label[data-pinned='true']", text: blank_label)
    expect(page).to have_css("[data-page-skeleton-swatches]", count: 2)
  end

  it "frames the selected skeleton's embed preview and links to its full preview" do
    render_picker(selected: glass.key)

    expect(page).to have_css("iframe[src='#{embed_path(glass.key)}'][sandbox='allow-same-origin allow-scripts']")
    expect(page).to have_css("iframe[title='#{I18n.t("platform_page_skeletons.domain.picker.frame_title", name: "Picker Glass")}']")
    expect(page).to have_css("[data-page-skeleton-picker-target='viewport']:not([hidden])", visible: :all)
    expect(page).to have_css("[data-page-skeleton-picker-target='empty'][hidden]", visible: :all)
    expect(page).to have_css("[data-page-skeleton-picker-target='name']", text: "Picker Glass")
    expect(page).to have_link(I18n.t("platform_page_skeletons.form.open_preview"),
                              href: "/#{platform_id}/admin/maintenance/platform/page_skeletons/#{glass.key}/preview")
    expect(page).to have_css("[data-page-skeleton-picker-frame-title-value='#{I18n.t("platform_page_skeletons.domain.picker.frame_title", name: "{name}")}']")
  end

  it "shows the empty preview and checks none when nothing is selected" do
    render_picker(selected: nil)

    expect(page).to have_css("input#test-skeleton-option-none[checked]", visible: :all)
    expect(page).to have_css("iframe:not([src])", visible: :all)
    expect(page).to have_css("[data-page-skeleton-picker-target='viewport'][hidden]", visible: :all)
    expect(page).to have_css("[data-page-skeleton-picker-target='link'][hidden]", visible: :all)
    expect(page).to have_text(I18n.t("platform_page_skeletons.domain.picker.none_title"))
    expect(page).to have_text(I18n.t("platform_page_skeletons.domain.picker.none_description"))
  end

  it "offers counted category filters only for categories that have skeletons" do
    render_picker(selected: nil)

    expect(page).to have_css("button[data-category=''][aria-pressed='true']", text: /#{I18n.t("platform_page_skeletons.filters.all")}\s+2/)
    expect(page).to have_css("button[data-category='general']", text: /#{I18n.t("page_skeletons.categories.general")}\s+1/)
    expect(page).to have_css("button[data-category='mobile']", text: /#{I18n.t("page_skeletons.categories.mobile")}\s+1/)
    expect(page).not_to have_css("button[data-category='landing']")
  end

  it "skips the category filters when every skeleton shares one category" do
    render_picker(selected: nil, skeletons: [glass])

    expect(page).not_to have_css("button[data-category]")
  end

  it "badges an archived skeleton kept for the stored key" do
    glass.update!(archived: true)
    render_picker(selected: glass.key)

    expect(page).to have_css("label[for='test-skeleton-option-picker_glass']", text: I18n.t("platform_page_skeletons.badges.archived"))
  end
end
