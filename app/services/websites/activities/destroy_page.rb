# frozen_string_literal: true

module Websites
  module Activities
    class DestroyPage
      Result = Struct.new(:success?, :model, :errors, keyword_init: true)

      # Serialized with SavePage's home promotion: the home check reads the
      # page as it is once no promotion can be in flight.
      def self.call(page:)
        PageShortcuts::Collisions.with_customer_lock(customer_id: page.customer_id) do
          WebsitePage.for_customer(page.customer_id).scoping(all_queries: true) { page.reload }
          if page.home?
            return Result.new(
              success?: false,
              model: page,
              errors: [ I18n.t("website.errors.home_required") ]
            )
          end

          page.destroy!
        end
        Result.new(success?: true, model: page, errors: [])
      rescue ActiveRecord::RecordNotFound
        Result.new(success?: true, model: page, errors: [])
      end
    end
  end
end
