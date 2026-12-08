# frozen_string_literal: true

module Pages
  module Activities
    # Merges presentation keys (layout, page skeleton, copy, highlights) and
    # per-field copy onto a page's configuration and saves a new version.
    # Provided keys replace stored values; omitted keys stay as they are.
    class ApplyPresentation
      Result = Struct.new(:ok, :page, :errors, keyword_init: true)

      def self.call(...) = new(...).call

      def initialize(page:, presentation: {}, fields: nil)
        @page = page
        @presentation = presentation.to_h.stringify_keys
        @fields = fields
      end

      def call
        @page.configuration_json = merged_configuration
        @page.commit_description = I18n.t("page_skeletons.version_description")
        return Result.new(ok: true, page: @page, errors: []) if @page.save

        Result.new(ok: false, page: @page, errors: @page.errors.full_messages)
      end

      private

      def merged_configuration
        config = @page.configuration_json.is_a?(Hash) ? @page.configuration_json.deep_dup : {}
        stored = PageSkeletons::Presentation.from_hash(config["presentation"]).to_h
        config["presentation"] = PageSkeletons::Presentation.from_hash(stored.merge(@presentation)).to_h
        @fields.nil? ? config : PageSkeletons.apply_field_copy(config, @fields)
      end
    end
  end
end
