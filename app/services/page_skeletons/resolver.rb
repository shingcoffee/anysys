# frozen_string_literal: true

module PageSkeletons
  class Resolver
    def self.call(...) = new(...).call

    def initialize(page:, journey: nil, journey_step: nil)
      @page = page
      @journey = journey
      @journey_step = journey_step
    end

    def call
      profile = FormProfile.call(@page, visible: field_boundary.method(:visible_field?))
      presentation = Presentation.from(@page)
      style = resolve_style(presentation)
      key = resolve_key(presentation, profile, style)
      eyebrow, title = heading(presentation)
      theme = effective_theme(style)
      Layout.new(
        key: key,
        presentation: presentation,
        profile: profile,
        eyebrow: eyebrow,
        title: title,
        subtitle: presentation.subtitle.presence || @page.description.to_s.squish.presence,
        intro: CLAIMS_INTRO.include?(key) ? profile.intro : [],
        form_width: form_width(key, profile),
        purpose: purpose(profile),
        journey_rail: key == "stepper" && @journey.present?,
        style: style,
        theme: theme
      )
    end

    private

    NAME_SEPARATOR = /\A(.{1,60}?):\s+(\S.*)\z/

    # The same audience boundary PageContentGenerator renders with, so the
    # layout never sizes for, or names, a field this viewer cannot see.
    def field_boundary
      audience = EntityAttributeAudience.for_user(Current.user, customer_id: Current.customer_id || @page.customer_id)
      Pages::FormParams.new(page: @page, entity: @page.entity, params: {}, audience: audience)
    end

    # Journey pages are named "Journey: Step"; without stored copy the
    # journey becomes the eyebrow and the step the title.
    def heading(presentation)
      name = @page.name.to_s.squish
      return [presentation.eyebrow, presentation.title.presence || name] if presentation.title.present? || presentation.eyebrow.present?

      match = NAME_SEPARATOR.match(name)
      return ["", name] unless match
      return ["", match[2]] if match[1].casecmp?(match[2])

      [match[1], match[2]]
    end

    def resolve_style(presentation)
      return if presentation.page_skeleton == "none"

      record = active_skeleton(presentation.page_skeleton) if presentation.page_skeleton.present?
      record ||= active_skeleton(domain_skeleton_key)
      record&.style
    end

    def active_skeleton(key)
      token = key.to_s
      return if token.blank? || token == "none" || token == "domain"

      PageSkeleton.active.find_by(key: token)
    end

    def domain_skeleton_key
      customer_id = Current.customer_id || @page.customer_id
      entity_id = @page.entity_id
      return if customer_id.blank? || entity_id.blank?

      EntityDomain.for_customer(customer_id)
                  .joins(:memberships)
                  .where(entity_domain_memberships: { customer_id: customer_id, entity_id: entity_id })
                  .pick(:page_skeleton_key)
    end

    def effective_theme(style)
      return unless style

      page_theme = @page.configuration_json.is_a?(Hash) ? (@page.configuration_json["theme"] || {}) : {}
      page_theme = {} unless page_theme.is_a?(Hash)
      page_theme.deep_stringify_keys.deep_merge(style.theme)
    end

    def resolve_key(presentation, profile, style)
      return presentation.skeleton if KEYS.include?(presentation.skeleton)

      modes = submission_modes
      return "editorial" if !profile.has_inputs && modes != %w[update]
      return "document" if modes == %w[update]
      return "stepper" if @journey.present?
      return "classic" if profile.steps > 1

      preferred = style&.frame.to_s
      if KEYS.include?(preferred) &&
          FrameFit.fits?(preferred, profile, highlights: presentation.highlights, journey: @journey,
                         purpose: purpose(profile), update_only: modes == %w[update])
        return preferred
      end

      return "canvas" if profile.max_row_columns >= 3 || profile.columns_elements.positive? || profile.weight > 30
      return "sections" if profile.sections.size >= 2 && profile.weight > 12
      return "sidebar" if profile.weight > 18

      highlights_empty = presentation.highlights.empty?
      return "cover" if purpose(profile) == :sign_up && profile.inputs <= 3 && highlights_empty
      return "minimal" if profile.inputs <= 3 && profile.weight <= 4 && profile.tall_inputs == 0 && highlights_empty
      return "spotlight" if profile.weight <= 9 && profile.max_row_columns <= 2 && profile.tall_inputs <= 1
      return "hero" if profile.weight <= 18

      "classic"
    end

    def form_width(key, profile)
      cramped = profile.max_row_columns >= 3 || profile.columns_elements.positive? || profile.tall_inputs.positive?
      return :wide if key == "editorial" || key == "canvas"
      if key == "minimal" || key == "cover"
        return :wide if profile.max_row_columns >= 3 || profile.columns_elements.positive?
        return :regular if cramped

        return :narrow
      end
      return :regular if key == "sidebar" || key == "sections"
      return :wide if profile.max_row_columns >= 3 || profile.columns_elements.positive? || profile.weight > 18

      narrow = profile.inputs <= 4 && profile.max_row_columns <= 2 && profile.tall_inputs == 0
      return :regular if key == "spotlight" && narrow
      return :narrow if narrow

      :regular
    end

    def purpose(profile)
      return :content unless profile.has_inputs
      return :update if submission_modes == %w[update]
      return :sign_up if sign_up_page?
      return :continue if continuing?

      :create
    end

    def submission_modes
      Array(@page.submission_modes).map(&:to_s)
    end

    # Matches the shared singleton by UUID, or a per-customer copy whose uuid
    # is derived from it — never fetch/create the flowchart.
    def sign_up_page?
      flowchart = @page.flowchart
      return false unless flowchart

      uuid = flowchart.uuid.to_s
      return true if uuid == Flowcharts::SignUpPageFlowchart::UUID

      cid = flowchart.customer_id
      cid.present? && uuid == Digest::UUID.uuid_v5(Flowcharts::SignUpPageFlowchart::UUID, cid.to_s)
    end

    def continuing?
      return false unless @journey && @journey_step

      steps = @journey.steps_definition.progress_steps
      index = steps.index { |step| step.key.to_s == @journey_step.key.to_s }
      index && index < steps.size - 1
    end
  end
end
