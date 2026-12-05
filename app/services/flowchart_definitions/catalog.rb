# frozen_string_literal: true

module FlowchartDefinitions
  # Snapshot of live flowcharts for the assistant: the customer's own, which
  # it may update by id, and (for page processing) the shared ones a page may
  # also use.
  class Catalog
    def self.for_customer(customer_id)
      new(customer_id).documents
    end

    def self.for_pages(customer_id)
      new(customer_id, shared: true).documents
    end

    def initialize(customer_id, shared: false)
      @customer_id = customer_id
      @shared = shared
    end

    def documents
      scope.map { |flowchart| document(flowchart) }
    end

    private

    def scope
      customer_ids = @shared ? [@customer_id, nil] : @customer_id
      Flowchart.where(customer_id: customer_ids).order(Arel.sql("customer_id IS NULL")).by_name.order(:id)
    end

    # A shared flowchart's description is platform copy that talks about
    # flowcharts, which tenant admins never see.
    def document(flowchart)
      row = { "id" => flowchart.id, "name" => flowchart.name, "status" => flowchart.status }
      return row.merge("shared" => true) if @shared && flowchart.shared?

      row.merge("description" => flowchart.description)
    end
  end
end
