# frozen_string_literal: true

require_relative "builtin_surface"

module Member
  module Sources
    # One entry per launched member journey that opens on a page, linking to
    # that page, which starts the journey (Journeys::Starter). A journey that
    # starts from a record is offered on the member's record page instead
    # (Journeys::RecordStarts); one that starts with a user step is staff's.
    class Journeys < Member::SurfaceSource
      MEMBER = EntityAttributeAudience::MEMBER
      # After the core pages and module entries. One position for every journey,
      # so the menu's stable sort keeps the order #surfaces lists them in.
      DEFAULT_POSITION = 100

      def self.key         ; :journeys ; end
      def self.name        ; I18n.t("maint_core.nav.journeys") ; end
      def self.description ; I18n.t("admin_settings.member.sources.journeys.description") ; end
      def self.position    ; 25 ; end

      # Action keys of the pages the customer's launched member journeys walk.
      # Such a page only works inside its journey; a draft starts nothing
      # (Journeys::Starter.for_page reads launched journeys), so its pages stay
      # standalone until it launches.
      def self.step_keys(customer)
        member_journeys(customer).launched.flat_map { |journey| journey.steps_definition.action_keys }.compact.to_set
      end

      # By domain name, then the order each domain runs its journeys in.
      def self.member_journeys(customer)
        Journey.for_customer(customer.id).for_any_audience([MEMBER])
               .joins(:entity_domain).order(Arel.sql("LOWER(entity_domains.name)"), :position, :id)
      end

      def surfaces
        starts = self.class.member_journeys(customer).launched.filter_map do |journey|
          step = journey.steps_definition.first_step
          [journey, step.action_key] if step&.page?
        end
        pages = ::Pages::ActionResolver.pages_for(customer_id: customer.id, action_keys: starts.map(&:last), audience: MEMBER)

        starts.filter_map do |journey, action_key|
          page = pages[action_key] or next

          BuiltinSurface.new(
            key: :"journey_#{journey.id}",
            label: journey.name,
            icon: :document_text,
            path_seg: "pages/#{page.id}",
            default_position: DEFAULT_POSITION,
            default_enabled: true,
            domain_id: journey.entity_domain_id
          )
        end
      end

      register!
    end
  end
end
