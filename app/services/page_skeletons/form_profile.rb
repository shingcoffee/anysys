# frozen_string_literal: true

module PageSkeletons
  class FormProfile
    Result = Data.define(:inputs, :tall_inputs, :weight, :max_row_columns, :columns_elements, :steps, :has_inputs,
                         :fields, :intro, :sections, :media, :max_options)

    WIDTH_COLS = { "full" => 12, "three_quarters" => 9, "two_thirds" => 8, "half" => 6, "third" => 4, "quarter" => 3 }.freeze
    FULL_ROW_LAYOUT_TYPES = %w[section divider heading paragraph spacer alert callout quote columns card list code_block progress_bar video image button].freeze
    UNIT_ONE = %w[text email tel url number date time select search password hidden color currency range datetime-local month week].freeze
    TEXTAREA = %w[textarea rich-text].freeze
    FILES = %w[file image].freeze
    CHOICE = %w[radio checkbox].freeze
    OPTION_TYPES = %w[radio checkbox select multi-select].freeze
    MEDIA_TYPES = %w[image video].freeze
    SECTION_TYPES = %w[section heading].freeze
    def self.call(...) = new(...).call

    # +visible+ (callable, field hash -> bool) drops inputs hidden from the
    # viewer; nil counts every input.
    def initialize(page, visible: nil)
      @page = page
      @visible = visible
    end

    def call
      pages = pages_config
      stats = pages.each_with_object(blank_stats) { |step, acc| walk_fields(Array(step["fields"]), acc) }
      intro = pages.size == 1 ? leading_intro(Array(pages.first["fields"])) : []
      intro = [] if introduces_hidden_input?(Array(pages.first&.dig("fields")), intro.size)
      Result.new(
        inputs: stats[:inputs],
        tall_inputs: stats[:tall],
        weight: stats[:weight],
        max_row_columns: [stats[:max_row], 1].max.clamp(1, 4),
        columns_elements: stats[:columns],
        steps: pages.size,
        has_inputs: stats[:inputs].positive?,
        fields: stats[:fields],
        intro: intro,
        sections: collect_sections(pages),
        media: stats[:media],
        max_options: stats[:max_options]
      )
    end

    private

    def pages_config
      config = @page.respond_to?(:configuration_json) ? @page.configuration_json : nil
      config = {} unless config.is_a?(Hash)
      pages = Array(config["pages"]).grep(Hash)
      return pages if pages.any?
      return [{ "fields" => Array(config["fields"]) }] if config.key?("fields")

      []
    end

    def blank_stats
      { inputs: 0, tall: 0, weight: 0, max_row: 0, columns: 0, fields: [], media: 0, max_options: 0 }
    end

    def walk_fields(fields, stats)
      group_into_rows(Array(fields)).each do |row|
        input_count = 0
        row.each do |field|
          next unless field.is_a?(Hash)

          if field["field_type"] == "columns"
            stats[:columns] += 1
            Array(field["columns"]).grep(Hash).each { |column| walk_fields(Array(column["fields"]), stats) }
            next
          end
          if field["property_type"] == "layout"
            stats[:media] += 1 if MEDIA_TYPES.include?(field["field_type"].to_s)
            next
          end
          next if @visible && !@visible.call(field)

          info = field_info(field)
          units = weight_for(field)
          stats[:inputs] += 1
          stats[:weight] += units
          stats[:tall] += 1 if units >= 2
          stats[:fields] << info
          input_count += 1
          option_count = Array(field["options"]).size
          stats[:max_options] = option_count if OPTION_TYPES.include?(info.html_type) && option_count > stats[:max_options]
        end
        stats[:max_row] = input_count if input_count > stats[:max_row]
      end
    end

    def group_into_rows(fields)
      rows = []
      current = []
      used = 0
      fields.each do |field|
        unless field.is_a?(Hash)
          rows << current.dup unless current.empty?
          current = []
          used = 0
          next
        end

        full_row = field["property_type"] == "layout" && FULL_ROW_LAYOUT_TYPES.include?(field["field_type"].to_s)
        if full_row
          rows << current.dup unless current.empty?
          current = []
          used = 0
          rows << [field]
          next
        end

        cols = WIDTH_COLS[field["width"].to_s] || 12
        if used + cols > 12 && current.any?
          rows << current.dup
          current = []
          used = 0
        end
        current << field
        used += cols
      end
      rows << current unless current.empty?
      rows
    end

    def leading_intro(fields)
      Array(fields).each_with_object([]) do |field, intro|
        break intro unless field.is_a?(Hash)

        type = field["field_type"].to_s
        break intro unless field["property_type"] == "layout" && %w[heading paragraph].include?(type)

        intro << { "type" => type, "text" => (field["content"].presence || field["label"]).to_s }
      end
    end

    # Copy heading an input the viewer cannot see stays in the form rather
    # than being promoted into the skeleton's header.
    def introduces_hidden_input?(fields, intro_size)
      return false if @visible.nil? || intro_size.zero?

      following = fields.drop(intro_size).find { |field| field.is_a?(Hash) && field["property_type"] != "layout" }
      following.present? && !@visible.call(following)
    end

    def field_info(field)
      html_type = field["html_type"].presence || field["field_type"].to_s
      FieldInfo.new(
        slug: (field["property_slug"].presence || field["id"]).to_s,
        label: field["label"].to_s,
        html_type: html_type.to_s
      )
    end

    def weight_for(field)
      html_type = (field["html_type"].presence || field["field_type"]).to_s
      return textarea_weight(field) if TEXTAREA.include?(html_type)
      return 3 if FILES.include?(html_type) || html_type == "signature"
      return 2 if html_type == "multi-select"
      return choice_weight(field) if CHOICE.include?(html_type)
      return 1 if UNIT_ONE.include?(html_type) || %w[rating switch].include?(html_type)

      1
    end

    def textarea_weight(field)
      rows = field["rows"].to_i
      rows = 3 unless LIMITS[:rows].cover?(rows)
      (rows / 2.0).round
    end

    def choice_weight(field)
      count = Array(field["options"]).size
      [(count / 3.0).ceil, 1].max
    end

    # Every heading/section, including a leading one: the sections layout
    # keeps them in the form and indexes them instead of claiming an intro.
    def collect_sections(pages)
      pages.flat_map { |step| sections_from(Array(step["fields"])) }
    end

    def sections_from(fields)
      flat = flatten_tree(fields)
      sections = []
      flat.each_with_index do |field, index|
        next unless section_layout?(field)

        title = section_title(field)
        anchor = PageSkeletons.section_anchor(field)
        next if title.blank? || anchor.nil?
        next if skip_hidden_section?(flat, index)

        sections << Section.new(anchor: anchor, title: title)
      end
      sections
    end

    def flatten_tree(fields)
      Array(fields).each_with_object([]) do |field, acc|
        next unless field.is_a?(Hash)

        if field["field_type"] == "columns"
          Array(field["columns"]).grep(Hash).each { |column| acc.concat(flatten_tree(Array(column["fields"]))) }
        else
          acc << field
        end
      end
    end

    def section_layout?(field)
      field["property_type"] == "layout" && SECTION_TYPES.include?(field["field_type"].to_s)
    end

    def section_title(field)
      text = field["field_type"].to_s == "section" ? field["label"] : (field["content"].presence || field["label"])
      text.to_s.squish
    end

    def skip_hidden_section?(flat, index)
      return false if @visible.nil?

      rest = []
      ((index + 1)...flat.size).each do |cursor|
        break if section_layout?(flat[cursor])

        rest << flat[cursor]
      end
      inputs = rest.reject { |field| field["property_type"] == "layout" }
      return false if inputs.empty?

      inputs.none? { |field| @visible.call(field) }
    end
  end
end
