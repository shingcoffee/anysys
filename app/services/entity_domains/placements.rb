# frozen_string_literal: true

module EntityDomains
  # Maps entity/page ids onto this customer's domain ids. Page placement uses
  # the same effective bound entity as Admin::Pages::BrowseScope (the
  # customer's override head for a shared page).
  module Placements
    module_function

    def for_entities(customer_id)
      EntityDomainMembership.for_customer(customer_id).pluck(:entity_id, :entity_domain_id).to_h
    end

    def domain_id_for(entity_id, domains)
      entity_id && domains[entity_id.to_i]
    end

    # `entity_by_page` is page_id => effective entity id (or nil).
    def for_entity_ids(customer_id, entity_by_page, domains: nil)
      return {} if entity_by_page.blank?

      domains ||= for_entities(customer_id)
      entity_by_page.each_with_object({}) do |(page_id, entity_id), hash|
        hash[page_id] = domain_id_for(entity_id, domains)
      end
    end

    # Every accessible page as `[page_id, effective_entity_id, flowchart_id]`.
    def page_rows(customer_id, page_ids: nil)
      pages = Page.arel_table
      scope = Admin::Pages::BrowseScope.new(customer_id: customer_id).all
      scope = scope.where(id: page_ids) if page_ids
      scope.pluck(pages[:id], Arel.sql(Admin::Pages::BrowseScope::ENTITY_ID_SQL), pages[:flowchart_id])
    end

    def for_pages(customer_id, pages)
      ids = Array(pages).map(&:id)
      return {} if ids.empty?

      entity_by_page = page_rows(customer_id, page_ids: ids).to_h { |id, entity_id, _flowchart_id| [id, entity_id] }
      for_entity_ids(customer_id, ids.to_h { |id| [id, entity_by_page[id]] })
    end
  end
end
