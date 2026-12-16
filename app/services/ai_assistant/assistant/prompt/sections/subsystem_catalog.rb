# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        # A customer admin's existing sub-systems, so a build can extend one
        # by name instead of starting a near-duplicate.
        class SubsystemCatalog < Section
          heads "This workspace's management systems"

          private

          def body
            systems = context.subsystems
            return "This workspace has no management systems yet, so every build starts a new one." if systems.empty?

            <<~TEXT
              The management systems already in this workspace. To add to or change one, start a build whose
              `domain` `name` is that system's name exactly, with the whole brief and the change; any other
              name starts a new system.

              ```json
              #{json(systems)}
              ```
            TEXT
          end
        end
      end
    end
  end
end
