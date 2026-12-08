# frozen_string_literal: true

module FormFields
  class ColumnsElementComponent < BaseElementComponent
    LAYOUT_CLASSES = {
      "50-50"       => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @xl:grid-cols-2",
      "33-33-33"    => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @md:grid-cols-2 @2xl:grid-cols-3",
      "25-25-25-25" => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @md:grid-cols-2 @3xl:grid-cols-4",
      "66-33"       => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @2xl:grid-cols-[2fr_1fr]",
      "33-66"       => "grid grid-cols-1 gap-6 [&>*]:min-w-0 @2xl:grid-cols-[1fr_2fr]"
    }.freeze

    attr_reader :column_layout, :columns

    def initialize(column_layout: "50-50", columns: [], theme: {})
      super(theme: theme)
      @column_layout = column_layout
      @columns = columns
    end

    def grid_classes
      LAYOUT_CLASSES[column_layout] || LAYOUT_CLASSES["50-50"]
    end

    def column_count
      columns.size
    end
  end
end
