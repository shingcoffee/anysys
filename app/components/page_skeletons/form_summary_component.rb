# frozen_string_literal: true

module PageSkeletons
  # Field-name chips and an estimated duration. BrandPanel uses tone: :brand;
  # sidebar / canvas use the light surface so the ASKED_LIMIT logic lives once.
  class FormSummaryComponent < ApplicationComponent
    ASKED_LIMIT = 6
    SECONDS_PER_WEIGHT = 12
    TONES = %i[light brand].freeze

    def initialize(layout:, palette:, tone: :light, compact: false)
      @layout = layout
      @palette = palette
      @tone = TONES.include?(tone.to_sym) ? tone.to_sym : :light
      @compact = compact
    end

    attr_reader :layout, :palette

    def render?
      field_labels.any?
    end

    def brand?
      @tone == :brand
    end

    def compact?
      @compact
    end

    def asked_fields
      field_labels.first(ASKED_LIMIT)
    end

    def more_fields
      [field_labels.size - ASKED_LIMIT, 0].max
    end

    def field_count
      field_labels.size
    end

    def minutes
      [(layout.profile.weight.to_i * SECONDS_PER_WEIGHT / 60.0).ceil, 1].max
    end

    def card_classes
      if brand?
        "mt-8 rounded-2xl bg-white/[0.07] p-5 ring-1 ring-white/15 backdrop-blur-sm sm:p-6"
      else
        "rounded-2xl bg-white p-5 shadow-elevated ring-1 ring-slate-200/80 sm:p-6"
      end
    end

    def heading_classes
      brand? ? "text-[11px] font-semibold uppercase tracking-[0.16em] #{palette.eyebrow_on_brand}" : "text-[11px] font-semibold uppercase tracking-[0.16em] #{palette.eyebrow}"
    end

    def duration_classes
      brand? ? "inline-flex items-center gap-1.5 text-xs font-medium #{palette.eyebrow_on_brand_muted}" : "inline-flex items-center gap-1.5 text-xs font-medium text-slate-500"
    end

    def chip_classes
      if brand?
        "inline-flex max-w-full min-w-0 items-center gap-1.5 rounded-full sm:max-w-64 bg-white/10 px-3 py-1 text-xs font-medium text-white ring-1 ring-white/15"
      else
        "inline-flex max-w-full min-w-0 items-center gap-1.5 rounded-full sm:max-w-64 px-3 py-1 text-xs font-medium #{palette.chip}"
      end
    end

    def more_classes
      brand? ? "inline-flex items-center rounded-full px-3 py-1 text-xs font-medium #{palette.eyebrow_on_brand_muted}" : "inline-flex items-center rounded-full px-3 py-1 text-xs font-medium text-slate-500"
    end

    def compact_chip_classes
      "inline-flex items-center gap-1.5 rounded-full px-3 py-1 text-xs font-medium #{palette.chip}"
    end

    def field_labels
      @field_labels ||= Array(layout.profile&.fields).filter_map { |field| field_label_for(field) }
    end

    private

    def field_label_for(field)
      label =
        if field.respond_to?(:label)
          field.label
        elsif field.is_a?(Hash)
          field[:label] || field["label"]
        end
      label.to_s.squish.presence
    end
  end
end
