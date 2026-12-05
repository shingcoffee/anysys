# frozen_string_literal: true

module AiAssistant
  module Subsystems
    # Processing an earlier build of the customer wrote for the same journey
    # step, which a later build may rewrite in place. It is found by the
    # flowchart id that build recorded, so any other flowchart, even one with
    # the same name, stays out of a build's reach.
    module EarlierProcessing
      module_function

      def find(build, need)
        written_ids(build, need).each do |id|
          flowchart = Flowchart.find_by(customer_id: build.customer_id, id: id)
          return flowchart if flowchart
        end
        nil
      end

      # Newest build first.
      def written_ids(build, need)
        AiAssistant::SubsystemBuild.unscoped.where(customer_id: build.customer_id).where.not(id: build.id)
                                   .order(id: :desc).pluck(:results).filter_map do |results|
          written_id(results, need)
        end
      end

      def written_id(results, need)
        return unless results.is_a?(Hash) && results["processing"].is_a?(Hash)

        same = Array(results["needs"]).find do |row|
          row.is_a?(Hash) && row["journey"] == need["journey"] && row["step"].to_s == need["step"].to_s
        end
        state = same && results["processing"][same["name"]]
        state["flowchart_id"] if state.is_a?(Hash) && state["status"] == "created"
      end
    end
  end
end
