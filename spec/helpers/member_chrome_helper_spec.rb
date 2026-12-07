# frozen_string_literal: true

require "rails_helper"

RSpec.describe MemberChromeHelper, type: :helper do
  let(:customer) { create(:customer) }

  it "uses the violet platform brand theme" do
    theme = helper.member_theme

    expect(theme.tokens).to eq(Member::Chrome::BRAND_TOKENS)
    expect(theme.accent).to eq("violet")
    expect(theme).not_to be_dark
  end

  it "ignores the customer's public website theme" do
    create(:website, customer: customer, theme: { "appearance" => "dark", "accent" => "gold", "type" => "classic" })
    record = customer
    helper.define_singleton_method(:current_customer) { record }

    expect(helper.member_theme.tokens).to eq(Member::Chrome::BRAND_TOKENS)
    expect(helper.member_chrome.theme.accent).to eq("violet")
  end
end
