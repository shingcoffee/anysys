# frozen_string_literal: true

module PageSkeletons
  # Builds a Layout the owner preview can render through FrameComponent.
  class PreviewLayout
    def self.call(skeleton:, frame: nil)
      new(skeleton: skeleton, frame: frame).call
    end

    def initialize(skeleton:, frame: nil)
      @skeleton = skeleton
      @frame = frame
    end

    def call
      key = resolve_frame
      style = @skeleton.style
      presentation = build_presentation(key)
      Layout.new(
        key: key,
        presentation: presentation,
        profile: sample_profile,
        eyebrow: presentation.eyebrow,
        title: presentation.title,
        subtitle: presentation.subtitle,
        intro: [],
        form_width: :regular,
        purpose: :create,
        journey_rail: false,
        style: style,
        theme: style.theme
      )
    end

    private

    def resolve_frame
      raw = @frame.to_s.presence || @skeleton.frame.to_s
      return "classic" if raw.blank? || raw == AUTO

      KEYS.include?(raw) ? raw : "classic"
    end

    def build_presentation(key)
      Presentation.new(
        skeleton: key,
        eyebrow: I18n.t("platform_page_skeletons.preview.sample.eyebrow"),
        title: I18n.t("platform_page_skeletons.preview.sample.title"),
        subtitle: I18n.t("platform_page_skeletons.preview.sample.subtitle"),
        highlights: sample_highlights,
        note: I18n.t("platform_page_skeletons.preview.sample.note"),
        page_skeleton: @skeleton.key
      )
    end

    def sample_highlights
      4.times.map do |index|
        Highlight.new(
          icon: %w[check sparkles shield clock][index],
          title: I18n.t("platform_page_skeletons.preview.sample.highlights.#{index}.title"),
          body: I18n.t("platform_page_skeletons.preview.sample.highlights.#{index}.body")
        )
      end
    end

    def sample_profile
      fields = [
        FieldInfo.new(slug: "full_name", label: I18n.t("platform_page_skeletons.preview.sample.fields.full_name"), html_type: "text"),
        FieldInfo.new(slug: "email", label: I18n.t("platform_page_skeletons.preview.sample.fields.email"), html_type: "email"),
        FieldInfo.new(slug: "role", label: I18n.t("platform_page_skeletons.preview.sample.fields.role"), html_type: "select"),
        FieldInfo.new(slug: "plan", label: I18n.t("platform_page_skeletons.preview.sample.fields.plan"), html_type: "radio"),
        FieldInfo.new(slug: "notes", label: I18n.t("platform_page_skeletons.preview.sample.fields.notes"), html_type: "textarea"),
        FieldInfo.new(slug: "start_date", label: I18n.t("platform_page_skeletons.preview.sample.fields.start_date"), html_type: "date"),
        FieldInfo.new(slug: "terms", label: I18n.t("platform_page_skeletons.preview.sample.fields.terms"), html_type: "checkbox"),
        FieldInfo.new(slug: "attachment", label: I18n.t("platform_page_skeletons.preview.sample.fields.attachment"), html_type: "file")
      ]
      FormProfile::Result.new(
        inputs: fields.size,
        tall_inputs: 2,
        weight: fields.size + 4,
        max_row_columns: 3,
        columns_elements: 1,
        steps: 1,
        has_inputs: true,
        fields: fields,
        intro: [],
        sections: [
          Section.new(anchor: "page-section-contact", title: I18n.t("platform_page_skeletons.preview.sample.sections.contact")),
          Section.new(anchor: "page-section-details", title: I18n.t("platform_page_skeletons.preview.sample.sections.details"))
        ],
        media: 1,
        max_options: 4
      )
    end
  end
end
