# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        # A sub-system build's form processing: the flowchart contract with
        # its own reply rules and example, and no chat or update turns.
        class ProcessingContract < Section
          heads "Form processing output contract"

          private

          def body
            FlowchartDefinitions::StructureSchema.processing_prompt
          end
        end
      end
    end
  end
end
