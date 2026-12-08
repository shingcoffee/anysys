# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::FormHeaderComponent, type: :component do
  %w[sign_up create update continue].each do |purpose|
    it "words the heading for the #{purpose} purpose" do
      render_inline(described_class.new(purpose: purpose.to_sym))

      expect(page).to have_css("h2", text: I18n.t("comp_page_skeletons.form.heading.#{purpose}"))
    end
  end

  it "renders nothing for a content page" do
    render_inline(described_class.new(purpose: :content))

    expect(page).not_to have_css("h2")
  end

  it "renders the zh-CN heading" do
    I18n.with_locale(:"zh-CN") { render_inline(described_class.new(purpose: :sign_up)) }

    expect(page).to have_css("h2", text: "创建账户")
  end
end
