# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        class SubsystemBuilds < Section
          heads "Finishing a sub-system in the background"
          document "subsystem_builds"

          private

          def body = context.admin_only_builds? ? Document.read("subsystem_builds_admin") : document
        end
      end
    end
  end
end
