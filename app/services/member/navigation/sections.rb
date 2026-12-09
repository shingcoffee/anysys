# frozen_string_literal: true

module Member
  module Navigation
    # Splits the member menu into sidebar sections: an unlabelled lead section
    # with every item outside a domain (Home, module entries, ...), then one
    # section per domain, by name, holding that sub-system's journeys, pages and
    # record lists. Items keep their menu order inside a section.
    module Sections
      Section = Data.define(:key, :label, :items) do
        def lead? = label.nil?
      end

      def self.call(items, customer:)
        names = domain_names(items, customer)
        grouped = items.group_by { |item| names.key?(item.domain_id) ? item.domain_id : nil }

        lead = grouped[nil] ? [Section.new(key: :lead, label: nil, items: grouped[nil])] : []
        lead + names.map { |id, name| Section.new(key: :"domain_#{id}", label: name, items: grouped[id]) }
      end

      # Ordered by name; an id this customer has no domain for is left out.
      def self.domain_names(items, customer)
        ids = items.filter_map(&:domain_id).uniq
        return {} if ids.empty?

        EntityDomain.for_customer(customer.id).where(id: ids).by_name.pluck(:id, :name).to_h
      end
      private_class_method :domain_names
    end
  end
end
