# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        class FlowchartCatalog < Section
          heads "This workspace's flowcharts"

          private

          def body
            return nil unless context.flowchart_visible?

            catalog = context.flowchart_catalog
            return "This workspace has no flowcharts yet. Anything you define is a create." if catalog.empty?

            <<~TEXT
              Live customer-owned flowcharts in this tenant (id, name, status, description).
              To update one, put its id on the flowchart; leave id out to create a new flowchart.
              Names are labels and may repeat, so never pick a flowchart by its name.

              ```json
              #{json(catalog)}
              ```
            TEXT
          end
        end
      end
    end
  end
end
