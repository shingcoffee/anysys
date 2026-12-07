# frozen_string_literal: true

module EntityDomains
  # Arranges a customer's journeys into domain sections by each journey's
  # `entity_domain_id`. Every domain for the customer is listed (empty ones
  # included). Journeys whose domain is not one of this customer's sit in a
  # trailing ungrouped section, only when that group is non-empty.
  class JourneyLayout
    Item = Data.define(:journey)

    def self.call(...) = new(...).sections

    def initialize(customer_id:, journeys:)
      @customer_id = customer_id
      @journeys = Array(journeys)
    end

    def sections
      known_ids = domains.map(&:id).to_set
      items = Hash.new { |hash, key| hash[key] = [] }
      @journeys.each do |journey|
        key = known_ids.include?(journey.entity_domain_id) ? journey.entity_domain_id : nil
        items[key] << Item.new(journey: journey)
      end

      sections = domains.map { |domain| Layout::Section.new(domain: domain, items: items[domain.id]) }
      sections << Layout::Section.new(domain: nil, items: items[nil]) if items[nil].any?
      sections
    end

    private

    def domains
      @domains ||= EntityDomain.for_customer(@customer_id).by_name.to_a
    end
  end
end
