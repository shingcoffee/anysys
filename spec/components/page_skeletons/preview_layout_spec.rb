# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::PreviewLayout do
  include PageSkeletonsComponentHelpers

  def skeleton_double(frame: "auto", key: "preview_style", **tokens)
    style = build_style(key: key, frame: frame, **tokens)
    instance_double(PageSkeleton, key: key, frame: frame, style: style)
  end

  it "uses classic when the frame is auto" do
    layout = described_class.call(skeleton: skeleton_double(frame: "auto"), frame: "auto")
    expect(layout.key).to eq("classic")
    expect(layout.style.key).to eq("preview_style")
    expect(layout.theme).to include("primary_color" => "indigo")
  end

  it "honours an explicit frame and falls back for an unknown one" do
    skeleton = skeleton_double(frame: "spotlight")
    expect(described_class.call(skeleton: skeleton, frame: "hero").key).to eq("hero")
    expect(described_class.call(skeleton: skeleton, frame: "mystery").key).to eq("classic")
  end

  it "fills sample copy and four highlights" do
    layout = described_class.call(skeleton: skeleton_double)
    expect(layout.title).to eq(I18n.t("platform_page_skeletons.preview.sample.title"))
    expect(layout.presentation.highlights.size).to eq(4)
    expect(layout.profile.fields.size).to eq(8)
  end
end
