# frozen_string_literal: true

module FlowchartDefinitions
  module Assistant
    # Updates of live (non-deleted) customer-owned flowcharts, named by the
    # document's flowchart id, require an explicit confirmation from the first
    # persistable document, unless the caller already approved replacing that
    # one flowchart (`replaceable`, its id).
    class UpdatePolicy
      Decision = Struct.new(:existing_ids, :confirmed, keyword_init: true) do
        def permitted?
          existing_ids.empty? || confirmed
        end
      end

      def self.call(flowchart:, customer:, confirmed: false, replaceable: nil)
        new(flowchart: flowchart, customer: customer, confirmed: confirmed, replaceable: replaceable).call
      end

      def initialize(flowchart:, customer:, confirmed: false, replaceable: nil)
        @flowchart = flowchart
        @customer = customer
        @confirmed = Extraction.boolean(confirmed)
        @replaceable = replaceable
      end

      def call
        ids = existing_ids
        Decision.new(existing_ids: ids, confirmed: @confirmed || (@replaceable.present? && ids == [@replaceable]))
      end

      private

      def proposed_id
        return unless @flowchart.is_a?(Hash)

        @flowchart.stringify_keys["id"]
      end

      def existing_ids
        id = proposed_id
        return [] unless id.is_a?(Integer) && @customer.present?

        Flowchart.where(customer_id: @customer.id, id: id).pluck(:id)
      end
    end
  end
end
