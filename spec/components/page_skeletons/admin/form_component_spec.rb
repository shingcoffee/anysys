# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Admin::FormComponent, type: :component do
  let(:customer) { create(:customer) }

  it "posts a new skeleton with a key field and token selects" do
    skeleton = PageSkeleton.new(category: "general", frame: "auto", tokens: PageSkeletons::Tokens::DEFAULTS)
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id))
    expect(page).to have_field("page_skeleton[key]")
    expect(page).to have_field("page_skeleton[name]")
    expect(page).to have_select("page_skeleton[category]")
    expect(page).to have_select("page_skeleton[frame]")
    expect(page).to have_select("page_skeleton[tokens][accent]")
    expect(page).to have_select("page_skeleton[tokens][backdrop]")
    expect(page).to have_unchecked_field("page_skeleton[archived]")
  end

  it "omits the key field when editing and shows a preview link" do
    skeleton = PageSkeleton.create!(
      key: "edit_form_style",
      name: "Edit me",
      category: "general",
      frame: "hero",
      source_style: "cover",
      tokens: PageSkeletons::Tokens::DEFAULTS
    )
    render_inline(described_class.new(skeleton: skeleton, customer_id: customer.id, errors: ["Name is too long"]))
    expect(page).not_to have_field("page_skeleton[key]")
    expect(page).to have_text("Name is too long")
    expect(page).to have_text("cover")
    expect(page).to have_link(I18n.t("platform_page_skeletons.actions.preview"))
  end
end
