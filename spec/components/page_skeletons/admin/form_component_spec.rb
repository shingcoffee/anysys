# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Admin::FormComponent, type: :component do
  let(:customer) { create(:customer) }

  it "posts a new skeleton with a key field and token pickers" do
    skeleton = PageSkeleton.new(category: "general", frame: "auto", tokens: PageSkeletons::Tokens::DEFAULTS)
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id))

    expect(page).to have_css("form#page-skeleton-form[method='post']")
    expect(page).to have_field("page_skeleton[key]")
    expect(page).to have_field("page_skeleton[name]")
    expect(page).to have_select("page_skeleton[category]")
    expect(page).to have_select("page_skeleton[frame]")
    expect(page).to have_unchecked_field("page_skeleton[archived]")
    expect(page).to have_button(I18n.t("platform_page_skeletons.form.create"), count: 2)
    expect(page).to have_css("button[type='submit'][form='page-skeleton-form']")
    expect(page).not_to have_link(I18n.t("platform_page_skeletons.actions.preview"))
  end

  it "renders every token as a radio group with the stored value checked" do
    tokens = PageSkeletons::Tokens::DEFAULTS.merge("accent" => "rose", "backdrop" => "midnight")
    skeleton = PageSkeleton.new(category: "general", frame: "auto", tokens: tokens)
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id))

    PageSkeletons::Tokens::OPTIONS.each do |token, values|
      expect(page).to have_css("fieldset[data-token-group='#{token}'] input[type='radio'][name='page_skeleton[tokens][#{token}]']", count: values.size, visible: :all)
    end
    expect(page).to have_checked_field("page_skeleton_tokens_accent_rose", visible: :all)
    expect(page).to have_checked_field("page_skeleton_tokens_backdrop_midnight", visible: :all)
    expect(page).to have_checked_field("page_skeleton_tokens_corners_#{PageSkeletons::Tokens::DEFAULTS["corners"]}", visible: :all)
    expect(page).to have_css("label[for='page_skeleton_tokens_accent_rose'] .bg-rose-500")
  end

  it "omits the key field when editing and shows the look panel and preview links" do
    skeleton = PageSkeleton.create!(
      key: "edit_form_style",
      name: "Edit me",
      description: "A calm style.",
      category: "general",
      frame: "hero",
      source_style: "cover",
      tokens: PageSkeletons::Tokens::DEFAULTS
    )
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id, errors: ["Name is too long"]))

    expect(page).not_to have_field("page_skeleton[key]")
    expect(page).to have_css("h2", text: "Edit me")
    expect(page).to have_text("A calm style.")
    expect(page).to have_text("Name is too long")
    expect(page).to have_css("[data-page-skeleton-look] [data-catalog-thumbnail] [data-page-skeleton='hero']")
    expect(page).to have_css("[data-page-skeleton-look] dd", text: "edit_form_style")
    expect(page).to have_css("[data-page-skeleton-look] dd", text: "cover")
    expect(page).to have_link(I18n.t("platform_page_skeletons.actions.preview"))
    expect(page).to have_link(I18n.t("platform_page_skeletons.form.open_preview"))
    expect(page).to have_button(I18n.t("common.actions.save"), count: 2)
    expect(page).to have_link(I18n.t("website.platform.catalog.back"))
  end

  it "falls back to the edit description when the skeleton has none" do
    skeleton = PageSkeleton.create!(key: "bare_style", name: "Bare", category: "general", frame: "auto", tokens: {})
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id))

    expect(page).to have_text(I18n.t("platform_page_skeletons.edit.description", name: "Bare"))
    expect(page).not_to have_css("[data-page-skeleton-look] dt", text: I18n.t("platform_page_skeletons.form.source"))
  end
end
