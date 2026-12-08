# frozen_string_literal: true

require "rails_helper"

RSpec.describe FormFields::ColumnsElementComponent, type: :component do
  describe "rendering" do
    it "renders with default 50-50 layout" do
      render_inline(described_class.new) { "Column content" }

      expect(rendered_content).to include("grid grid-cols-1 gap-6")
      expect(rendered_content).to include("@xl:grid-cols-2")
      expect(rendered_content).to include("[&amp;&gt;*]:min-w-0")
      expect(rendered_content).not_to include("style=")
      expect(rendered_content).to have_text("Column content")
    end

    it "renders 33-33-33 layout" do
      render_inline(described_class.new(column_layout: "33-33-33")) { "Content" }

      expect(rendered_content).to include("@md:grid-cols-2")
      expect(rendered_content).to include("@2xl:grid-cols-3")
    end

    it "renders 25-25-25-25 layout" do
      render_inline(described_class.new(column_layout: "25-25-25-25")) { "Content" }

      expect(rendered_content).to include("@md:grid-cols-2")
      expect(rendered_content).to include("@3xl:grid-cols-4")
    end

    it "renders 66-33 layout without an inline style" do
      render_inline(described_class.new(column_layout: "66-33")) { "Content" }

      expect(rendered_content).to include("@2xl:grid-cols-[2fr_1fr]")
      expect(rendered_content).not_to include("style=")
    end

    it "renders 33-66 layout without an inline style" do
      render_inline(described_class.new(column_layout: "33-66")) { "Content" }

      expect(rendered_content).to include("@2xl:grid-cols-[1fr_2fr]")
      expect(rendered_content).not_to include("style=")
    end

    it "falls back to 50-50 for unknown layout" do
      render_inline(described_class.new(column_layout: "unknown")) { "Content" }

      expect(rendered_content).to include("@xl:grid-cols-2")
    end
  end

  describe "#grid_classes" do
    it "returns a container-adaptive class for each layout" do
      layouts = {
        "50-50" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @xl:grid-cols-2",
        "33-33-33" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @md:grid-cols-2 @2xl:grid-cols-3",
        "25-25-25-25" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @md:grid-cols-2 @3xl:grid-cols-4",
        "66-33" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @2xl:grid-cols-[2fr_1fr]",
        "33-66" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @2xl:grid-cols-[1fr_2fr]"
      }

      layouts.each do |layout, expected|
        component = described_class.new(column_layout: layout)
        expect(component.grid_classes).to eq(expected)
      end
    end
  end

  describe "#column_count" do
    it "returns the number of columns" do
      component = described_class.new(columns: [{}, {}, {}])
      expect(component.column_count).to eq(3)
    end

    it "returns 0 for empty columns" do
      component = described_class.new(columns: [])
      expect(component.column_count).to eq(0)
    end
  end
end
