# frozen_string_literal: true

module PageSkeletons
  class DocumentComponent < BaseComponent
    def initials
      words = title.to_s.split
      letters = if words.size >= 2
        "#{words[0][0]}#{words[1][0]}"
      else
        title.to_s[0, 2]
      end
      letters.to_s.upcase
    end

    def summary_rows
      fields = Array(layout.profile&.fields)
      fields.filter_map do |field|
        slug = field.respond_to?(:slug) ? field.slug : field[:slug] || field["slug"]
        label = field.respond_to?(:label) ? field.label : field[:label] || field["label"]
        value = lookup_value(slug)
        next unless scalar?(value)

        [label.to_s, value.to_s]
      end
    end

    def show_summary?
      summary_rows.any?
    end

    def form_column_classes
      show_summary? ? "min-w-0 lg:col-span-5" : "min-w-0 lg:col-span-12"
    end

    def summary_column_classes
      "lg:col-span-7"
    end

    private

    def lookup_value(slug)
      return if slug.nil?

      values[slug] || values[slug.to_s] || values[slug.to_sym]
    end

    def scalar?(value)
      return false if value.nil?
      return false if value.is_a?(Array) || value.is_a?(Hash)
      return false if value.respond_to?(:blank?) && value.blank?

      true
    end
  end
end
