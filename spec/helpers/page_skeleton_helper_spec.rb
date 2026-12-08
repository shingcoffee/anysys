# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletonHelper, type: :helper do
  it "uses a custom label when one is given" do
    expect(helper.page_submit_label("Send application")).to eq("Send application")
  end

  it "falls back to the generic submit copy when no skeleton is assigned" do
    expect(helper.page_submit_label).to eq(I18n.t("public_views.forms.submit"))
    expect(helper.page_submit_label("")).to eq(I18n.t("public_views.forms.submit"))
  end

  it "uses the skeleton purpose key when a layout is assigned" do
    helper.instance_variable_set(:@page_skeleton, double(submit_label_key: "page_skeletons.actions.create"))
    allow(helper).to receive(:t).and_call_original
    allow(helper).to receive(:t).with("page_skeletons.actions.create").and_return("Submit")

    expect(helper.page_submit_label).to eq("Submit")
  end

  it "translates the skeleton purpose submit label in zh-CN" do
    helper.instance_variable_set(:@page_skeleton, double(submit_label_key: "page_skeletons.actions.create"))

    expect(I18n.with_locale(:"zh-CN") { helper.page_submit_label }).to eq(
      I18n.t("page_skeletons.actions.create", locale: :"zh-CN")
    )
  end
end
