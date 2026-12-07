# frozen_string_literal: true

module EntityDomains
  # Arranges a customer's flowcharts into domain sections by the domains of
  # their bound pages. A flowchart appears in every domain it spans, and in
  # the trailing ungrouped section when it has no bound page or some bound
  # pages sit in no domain.
  class FlowchartLayout
    Item = Data.define(:flowchart, :pages, :domain_count)
    BoundPage = Data.define(:id, :name)

    def self.call(...) = new(...).sections

    def initialize(customer_id:, flowcharts:)
      @customer_id = customer_id
      @flowcharts = Array(flowcharts)
    end

    def sections
      items = Hash.new { |hash, key| hash[key] = [] }
      @flowcharts.each do |flowchart|
        pages = pages_for(flowchart)
        grouped, ungrouped = pages.partition { |page| placements[page.id] }
        domain_count = grouped.map { |page| placements[page.id] }.uniq.size

        grouped.group_by { |page| placements[page.id] }.each do |domain_id, domain_pages|
          items[domain_id] << Item.new(flowchart: flowchart, pages: domain_pages, domain_count: domain_count)
        end
        next unless grouped.empty? || ungrouped.any?

        items[nil] << Item.new(flowchart: flowchart, pages: ungrouped, domain_count: domain_count)
      end

      sections = domains.map { |domain| Layout::Section.new(domain: domain, items: items[domain.id]) }
      sections << Layout::Section.new(domain: nil, items: items[nil]) if items[nil].any?
      sections
    end

    private

    def domains
      @domains ||= EntityDomain.for_customer(@customer_id).by_name.to_a
    end

    def bound_page_rows
      @bound_page_rows ||= begin
        ids = @flowcharts.map(&:id)
        if ids.empty?
          []
        else
          pages = Page.arel_table
          Admin::Pages::BrowseScope.new(customer_id: @customer_id).all
                                   .where(flowchart_id: ids)
                                   .order(pages[:name])
                                   .pluck(pages[:id], pages[:name], pages[:flowchart_id],
                                          Arel.sql(Admin::Pages::BrowseScope::ENTITY_ID_SQL))
        end
      end
    end

    def pages_for(flowchart) = bound_pages_by_flowchart[flowchart.id] || []

    def bound_pages_by_flowchart
      @bound_pages_by_flowchart ||= bound_page_rows.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |row, hash|
        id, name, flowchart_id, _entity_id = row
        hash[flowchart_id] << BoundPage.new(id: id, name: name)
      end
    end

    def placements
      @placements ||= Placements.for_entity_ids(
        @customer_id,
        bound_page_rows.to_h { |id, _name, _flowchart_id, entity_id| [id, entity_id] }
      )
    end
  end
end
