# frozen_string_literal: true

require_relative "builtin_surface"

module Member
  module Sources
    # Launched member pages that open on their own. A page a member journey
    # walks is reached through the journey (Member::Sources::Journeys), and one
    # with locked inputs or that only edits a record needs the record it opens
    # on, so neither is a menu entry.
    class Pages < Member::SurfaceSource
      # Just after the journeys: both are things a member can do. One position
      # for every page, so the menu's stable sort keeps them in page order.
      DEFAULT_POSITION = 110

      def self.key         ; :pages ; end
      def self.name        ; I18n.t("admin_settings.member.sources.pages.name") ; end
      def self.description ; I18n.t("admin_settings.member.sources.pages.description") ; end
      def self.position    ; 30 ; end

      def surfaces
        journey_steps = Member::Sources::Journeys.step_keys(customer)
        domains = EntityDomains::Placements.for_entities(customer.id)
        action_winners(catalog).filter_map { |page|
          next unless standalone?(page, journey_steps)

          BuiltinSurface.new(
            key: :"page_#{page.id}",
            label: page.name,
            icon: :document_text,
            path_seg: "pages/#{page.id}",
            default_position: DEFAULT_POSITION,
            default_enabled: true,
            domain_id: EntityDomains::Placements.domain_id_for(page.entity_id, domains)
          )
        }
      end

      def catalog
        pages = ::Page.where(customer_id: [customer.id, nil]).launched.for_audience("member")
                      .includes(current_version: :content).order(:id).to_a
        preload_overrides(pages.select(&:shared?))
        pages
      end

      # Only this customer's override heads: a shared page reads its form
      # settings from them without a query of its own.
      def preload_overrides(shared)
        ActiveRecord::Associations::Preloader.new(
          records: shared, associations: :page_customer_heads, scope: ::PageCustomerHead.where(customer_id: customer.id)
        ).call
        ActiveRecord::Associations::Preloader.new(records: shared.flat_map(&:page_customer_heads),
                                                  associations: { current_version: :content }).call
      end

      # Same choice as ::Pages::ActionResolver.page_for, without a query per page:
      # one page per action key, a tenant page before a shared one.
      def action_winners(pages)
        keyed, unkeyed = pages.partition { |page| page.action_key.present? }
        winners = keyed.sort_by { |page| [page.customer_id ? 0 : 1, page.id] }.uniq(&:action_key)
        (unkeyed + winners).sort_by(&:id)
      end

      def standalone?(page, journey_steps)
        return false if journey_steps.include?(page.action_key)

        page.page_inputs.empty? && page.serves?(:create)
      end
      private :catalog, :preload_overrides, :action_winners, :standalone?

      register!
    end
  end
end
