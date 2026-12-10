# frozen_string_literal: true

module Websites
  module Activities
    # One-off media upgrade for a tenant's existing pages: fills blank image
    # slots and swaps retired stock photos for the layout palette's own shots.
    # New and edited pages already get this from Skeletons.decorate_sections,
    # so it runs only from `website:pages:fill_media`, never from a request.
    class FillPageMedia
      Result = Struct.new(:success?, :updated_ids, keyword_init: true)

      def self.call(customer_id:)
        updated_ids = []
        PageShortcuts::Collisions.with_customer_lock(customer_id: customer_id) do
          WebsitePage.for_customer(customer_id).order(:id).lock.each do |page|
            filled = Websites::Media.fill_sections(page.sections, page.layout_key.to_s.split("_").first)
            next if page.sections == filled

            page.update_columns(sections: filled)
            updated_ids << page.id
          end
        end
        Result.new(success?: true, updated_ids: updated_ids)
      end
    end
  end
end
