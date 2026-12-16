# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        class OperationTools < Section
          heads "Operation tools"
          document "operation_tools"

          private

          def body
            guide = context.builder? ? document : Document.read("operation_tools_customer")
            return guide if context.native_tools?

            [guide, json_convention, *operation_listings].join("\n\n")
          end

          def json_convention
            <<~TEXT
              This vendor has no native tools. Call a tool by returning only this JSON object,
              then finish with the final `{"intent","reply"}` envelope after the tool result:

              {"tool": "<name>", "arguments": { ... }}
            TEXT
          end

          def operation_listings
            ops_context = context.operations_context
            Operations.all.select { |operation| context.tool?(operation.key) && operation.available?(ops_context) }.map do |operation|
              definition = operation.tool_definition(ops_context)
              <<~TEXT
                ### `#{definition[:name]}`
                #{definition[:description]}

                ```json
                #{json(definition[:parameters])}
                ```
              TEXT
            end
          end
        end
      end
    end
  end
end
