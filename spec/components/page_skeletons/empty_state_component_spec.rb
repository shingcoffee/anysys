# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::EmptyStateComponent, type: :component do
  it "says the page has no content yet" do
    render_inline(described_class.new)

    expect(page).to have_css("p", text: I18n.t("public_views.public_pages.empty"))
    expect(page).to have_css("svg")
  end

  it "renders in zh-CN" do
    I18n.with_locale(:"zh-CN") { render_inline(described_class.new) }

    expect(page).to have_text("此表单暂无内容。")
  end
end
