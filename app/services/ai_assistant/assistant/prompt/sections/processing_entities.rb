# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        # The record types a build's form processing works with. Unlike the
        # chat catalog it carries no entity tools: processing only reads them.
        class ProcessingEntities < Section
          heads "Record types of this sub-system"

          private

          def body
            catalog = context.entity_catalog
            return nil if catalog.empty?

            <<~TEXT
              Live entity definitions this processing works with, in the public vocabulary. A step that
              names a record type takes its `id`; a step that names a field takes its attribute `slug`.
              A choice field accepts only its `options`, and a field with a `lifecycle` moves only along
              its transitions, for the audiences in `by`.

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
