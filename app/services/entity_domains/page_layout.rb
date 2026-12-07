# frozen_string_literal: true

module EntityDomains
  # Arranges a customer's pages into domain sections by the membership of
  # each page's effective bound entity. A page with no entity, or whose
  # entity is unplaced for this customer, sits in a trailing ungrouped section.
  class PageLayout
    Item = Data.define(:page, :processing)
    # The page's bound flowchart, or nil when unbound / missing / other-tenant.
    Processing = Data.define(:id, :name)

    def self.call(...) = new(...).sections

    def initialize(customer_id:, pages:)
      @customer_id = customer_id
      @pages = Array(pages)
    end

    def sections
      items = Hash.new { |hash, key| hash[key] = [] }
      @pages.each do |page|
        items[placements[page.id]] << Item.new(page: page, processing: processing_by_id[page.flowchart_id])
      end

      sections = domains.map { |domain| Layout::Section.new(domain: domain, items: items[domain.id]) }
      sections << Layout::Section.new(domain: nil, items: items[nil]) if items[nil].any?
      sections
    end

    private

    def domains
      @domains ||= EntityDomain.for_customer(@customer_id).by_name.to_a
    end

    def placements
      @placements ||= Placements.for_pages(@customer_id, @pages)
    end

    def processing_by_id
      @processing_by_id ||= begin
        ids = @pages.map(&:flowchart_id).compact.uniq
        if ids.empty?
          {}
        else
          Flowchart.where(id: ids, customer_id: [@customer_id, nil]).pluck(:id, :name)
                   .to_h { |id, name| [id, Processing.new(id: id, name: name)] }
        end
      end
    end
  end
end
