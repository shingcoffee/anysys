# frozen_string_literal: true

module Operations
  class SetPagePresentation < Base
    key "set_page_presentation"
    version 1
    title "Set page presentation"
    summary "Set the visitor-facing layout and copy of one of this workspace's own form pages: which layout to use, which visual style (page_skeleton) to use, the eyebrow, title, subtitle and note, up to four highlights, and per-field placeholder, help text and textarea rows. Name the page by page_id (generate_page returns it) or by the action key and audience list_catalog lists under pages; send exactly one of those two forms. Provided keys replace stored values; omitted keys stay as they are. Does not change processing. Applies immediately."
    schema "set_page_presentation.json"
    annotations read_only: false, destructive: false, idempotent: true, confirmation: :never
    insert_defaults false

    PRESENTATION_KEYS = %w[skeleton page_skeleton eyebrow title subtitle highlights note].freeze

    register!

    def validate(input)
      page = target_page(input)
      return [page_missing(input)] unless page

      unknown_fields(page, input) + Array.wrap(page_skeleton_missing(input["page_skeleton"]))
    end

    def plan(input)
      page = target_page(input)
      page ? [{ "kind" => "page", "action" => "updated", "name" => page.name }] : []
    end

    def perform(input)
      page = target_page(input)
      result = Pages::Activities::ApplyPresentation.call(
        page: page, presentation: input.slice(*PRESENTATION_KEYS), fields: input["fields"]
      )
      unless result.ok
        return Outcome.invalid(operation: self.class.key, violations: [
          Violation.new(pointer: "", code: "page.presentation_refused",
                        details: { "page" => page.name, "errors" => result.errors.to_sentence })
        ])
      end

      Outcome.succeeded(
        operation: self.class.key,
        data: { "page_id" => page.id, "presentation" => page.configuration_json["presentation"] },
        effects: [{ "kind" => "page", "action" => "updated", "name" => page.name }]
      )
    end

    private

    def target_page(input)
      @target_page ||= if input.key?("page_id")
        Page.where(customer_id: context.customer.id).find_by(id: input["page_id"])
      else
        Page.where(customer_id: context.customer.id, action_key: input["page"])
            .for_audience(input["audience"]).order(:id).first
      end
    end

    def page_missing(input)
      if input.key?("page_id")
        Violation.new(pointer: "/page_id", code: "page.id_not_found", details: { "id" => input["page_id"] })
      else
        Violation.new(pointer: "/page", code: "page.not_found",
                      details: { "key" => input["page"], "audience" => input["audience"] })
      end
    end

    def page_skeleton_missing(value)
      return if value.nil?

      token = value.to_s.strip
      return if token.blank? || token == "none" || token == "domain"
      return if PageSkeleton.active.exists?(key: token)

      Violation.new(pointer: "/page_skeleton", code: "page_skeleton.not_found", details: { "key" => token })
    end

    def unknown_fields(page, input)
      rows = Array(input["fields"]).grep(Hash)
      return [] if rows.empty?

      slugs = PageSkeletons::FormProfile.call(page).fields.map(&:slug)
      rows.each_with_index.filter_map do |row, index|
        slug = row["field"].to_s
        next if slugs.include?(slug)

        Violation.new(pointer: Pointer.join("/fields", index, "field"), code: "page.field_not_found",
                      details: { "field" => slug })
      end
    end
  end
end
