# frozen_string_literal: true

# Field-aware page layouts: a stored presentation hash, a form profile, and a
# resolved Layout the member/public shells render. See PageSkeletons::Resolver.
module PageSkeletons
  KEYS = %w[spotlight stepper classic editorial document minimal cover hero sidebar sections canvas].freeze
  AUTO = "auto"
  ICONS = %w[check sparkles shield lock clock calendar search bookmark book heart star user users mail phone
             map_pin credit_card document chart gift bolt globe home chat truck academic briefcase].freeze
  CLAIMS_INTRO = %w[spotlight stepper classic document minimal cover hero sidebar canvas].freeze
  LIMITS = {
    eyebrow: 60,
    title: 120,
    subtitle: 280,
    note: 200,
    highlight_title: 60,
    highlight_body: 160,
    highlights: 4,
    rows: 2..12
  }.freeze
  Highlight = Data.define(:icon, :title, :body)
  FieldInfo = Data.define(:slug, :label, :html_type)
  Section = Data.define(:anchor, :title)

  module_function

  def section_anchor(field)
    return unless field.is_a?(Hash)

    token = field["id"].to_s.parameterize
    return if token.blank?

    "page-section-#{token}"
  end

  # Merges per-field placeholder / help_text / rows onto matching input fields
  # (by property_slug, then id), walking columns. Unknown slugs are skipped.
  def apply_field_copy(config, copies)
    return config unless config.is_a?(Hash)

    by_slug = Array(copies).grep(Hash).each_with_object({}) do |row, acc|
      slug = row["field"].to_s
      acc[slug] = row if slug.present?
    end
    return config if by_slug.empty?

    next_config = config.dup
    next_config["pages"] = next_config["pages"].map { |step| patch_step(step, by_slug) } if next_config["pages"].is_a?(Array)
    next_config["fields"] = patch_fields(next_config["fields"], by_slug) if next_config["fields"].is_a?(Array)
    next_config
  end

  def patch_step(step, by_slug)
    return step unless step.is_a?(Hash)

    step.merge("fields" => patch_fields(Array(step["fields"]), by_slug))
  end
  module_function :patch_step

  def patch_fields(fields, by_slug)
    Array(fields).map { |field| patch_field(field, by_slug) }
  end
  module_function :patch_fields

  def patch_field(field, by_slug)
    return field unless field.is_a?(Hash)
    if field["field_type"] == "columns"
      return field.merge("columns" => Array(field["columns"]).map { |column| patch_column(column, by_slug) })
    end

    slug = field["property_slug"].to_s.presence || field["id"].to_s
    copy = by_slug[slug]
    return field unless copy

    field.merge(field_copy_patch(copy))
  end
  module_function :patch_field

  def patch_column(column, by_slug)
    column.is_a?(Hash) ? column.merge("fields" => patch_fields(Array(column["fields"]), by_slug)) : column
  end
  module_function :patch_column

  def field_copy_patch(copy)
    patch = {}
    patch["placeholder"] = copy["placeholder"].to_s if copy.key?("placeholder")
    patch["help_text"] = copy["help_text"].to_s if copy.key?("help_text")
    if copy.key?("rows")
      patch["rows"] = copy["rows"].to_i.clamp(LIMITS[:rows].begin, LIMITS[:rows].end)
    end
    patch
  end
  module_function :field_copy_patch
end
