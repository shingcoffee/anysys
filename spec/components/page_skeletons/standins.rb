# frozen_string_literal: true

# Builders for the PageSkeletons value objects the skeleton components render.
module PageSkeletonsComponentHelpers
  def page_double(primary_color: "indigo", font_family: "sans")
    double("Page", configuration_json: { "theme" => { "primary_color" => primary_color, "font_family" => font_family } })
  end

  def build_highlight(icon: "search", title: "Find records", body: "Search across the catalogue.")
    PageSkeletons::Highlight.new(icon: icon, title: title, body: body)
  end

  def build_section(anchor: "page-section-contact", title: "Contact")
    PageSkeletons::Section.new(anchor: anchor, title: title)
  end

  def build_presentation(skeleton: "classic", eyebrow: "Join us", title: "Your account",
                         subtitle: "A few details.", highlights: nil, note: "We never share your email.",
                         page_skeleton: nil)
    PageSkeletons::Presentation.new(
      skeleton: skeleton,
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      highlights: highlights || [build_highlight],
      note: note,
      page_skeleton: page_skeleton
    )
  end

  def build_profile(fields: [], intro: [], sections: [], media: 0, max_options: 0, **overrides)
    PageSkeletons::FormProfile::Result.new(
      inputs: fields.size,
      tall_inputs: 0,
      weight: fields.size,
      max_row_columns: 1,
      columns_elements: 0,
      steps: 1,
      has_inputs: fields.any?,
      fields: fields,
      intro: intro,
      sections: sections,
      media: media,
      max_options: max_options,
      **overrides
    )
  end

  def build_field(slug:, label:, html_type: "text")
    PageSkeletons::FieldInfo.new(slug: slug, label: label, html_type: html_type)
  end

  def build_style(key: "preview_style", name: "Preview", frame: "classic", **tokens)
    PageSkeletons::Style.new(
      key: key,
      name: name,
      frame: frame,
      tokens: PageSkeletons::Tokens.normalize(tokens)
    )
  end

  def build_layout(key: "classic", form_width: :regular, purpose: :create, journey_rail: false,
                   eyebrow: "Join us", title: "Your account", subtitle: "A few details.",
                   intro: [], highlights: nil, note: "We never share your email.",
                   fields: [], presentation: nil, profile: nil, sections: nil,
                   style: nil, theme: nil)
    presentation ||= build_presentation(
      skeleton: key,
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      highlights: highlights,
      note: note
    )
    profile ||= build_profile(fields: fields, intro: intro, sections: Array(sections))
    PageSkeletons::Layout.new(
      key: key,
      presentation: presentation,
      profile: profile,
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      intro: intro,
      form_width: form_width,
      purpose: purpose,
      journey_rail: journey_rail,
      style: style,
      theme: theme || style&.theme
    )
  end

  def render_frame(layout:, page: nil, shell: :public, brand_name: "Acme", **opts, &block)
    page ||= page_double
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    render_inline(
      PageSkeletons::FrameComponent.new(
        layout: layout,
        page: page,
        shell: shell,
        brand_name: brand_name,
        **opts
      )
    ) { html.html_safe }
  end
end
