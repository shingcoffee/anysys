# frozen_string_literal: true

# Spreadsheet-safe CSV cell values for every export. Text that a spreadsheet
# would evaluate as a formula is prefixed with an apostrophe; numbers, blanks
# and timestamps cannot start a formula and are kept typed.
module CsvCell
  FORMULA_TRIGGER = /\A[\s\uFEFF]*[=+\-@]|\A[\t\r\n]/

  module_function

  def safe(value)
    return value.iso8601 if value.respond_to?(:iso8601)
    return value if value.is_a?(Numeric) || value.nil?

    text = value.to_s
    text.match?(FORMULA_TRIGGER) ? "'#{text}" : text
  end
end
