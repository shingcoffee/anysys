# frozen_string_literal: true

module EntityDomains
  # Per-domain item counts for the owner-only maintenance indexes. Each value
  # equals the corresponding Layout / PageLayout / FlowchartLayout /
  # JourneyLayout section size for the same customer, without loading those
  # records. A flowchart counts once in every domain it serves, and also in
  # ungrouped when it is unbound or some bound pages sit in no domain.
  class ResourceCounts
    Counts = Data.define(:entities, :pages, :flowcharts, :journeys)
    Counts::ZERO = Counts.new(entities: 0, pages: 0, flowcharts: 0, journeys: 0).freeze

    UNGROUPED = "ungrouped"

    def self.call(...) = new(...).call

    def initialize(customer_id:)
      @customer_id = customer_id
    end

    def call
      tallies = blank_tallies
      count_entities(tallies)
      count_pages_and_flowcharts(tallies)
      count_journeys(tallies)
      tallies.transform_values { |row| Counts.new(**row) }
    end

    private

    def domain_ids
      @domain_ids ||= EntityDomain.for_customer(@customer_id).pluck(:id)
    end

    def known_ids
      @known_ids ||= domain_ids.to_set
    end

    def placements
      @placements ||= Placements.for_entities(@customer_id)
    end

    def blank_tallies
      (domain_ids.map(&:to_s) + [UNGROUPED]).index_with do
        { entities: 0, pages: 0, flowcharts: 0, journeys: 0 }
      end
    end

    def section_key(domain_id)
      return UNGROUPED if domain_id.nil?

      id = domain_id.to_i
      known_ids.include?(id) ? id.to_s : UNGROUPED
    end

    def count_entities(tallies)
      Catalog.entity_ids(@customer_id).each do |entity_id|
        tallies[section_key(placements[entity_id])][:entities] += 1
      end
    end

    def count_pages_and_flowcharts(tallies)
      pages_by_flowchart = {}
      Placements.page_rows(@customer_id).each do |_page_id, entity_id, flowchart_id|
        domain_id = Placements.domain_id_for(entity_id, placements)
        tallies[section_key(domain_id)][:pages] += 1
        next if flowchart_id.nil?

        (pages_by_flowchart[flowchart_id.to_i] ||= []) << domain_id
      end

      Flowchart.where(customer_id: [@customer_id, nil]).pluck(:id).each do |flowchart_id|
        bound_ids = pages_by_flowchart[flowchart_id] || []
        grouped = bound_ids.compact.uniq
        ungrouped = bound_ids.empty? || bound_ids.any?(&:nil?)
        grouped.each { |domain_id| tallies[section_key(domain_id)][:flowcharts] += 1 }
        tallies[UNGROUPED][:flowcharts] += 1 if ungrouped
      end
    end

    def count_journeys(tallies)
      Journey.for_customer(@customer_id).group(:entity_domain_id).count.each do |domain_id, count|
        tallies[section_key(domain_id)][:journeys] += count
      end
    end
  end
end
