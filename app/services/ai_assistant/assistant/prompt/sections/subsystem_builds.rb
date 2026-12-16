# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        class SubsystemBuilds < Section
          heads "Finishing a sub-system in the background"
          document "subsystem_builds"

          # Bullets that steer the owner's builder tools, exactly as the two
          # build documents word them. A customer admin can call only
          # start_subsystem_build, so these drop out of their prompt; the
          # customer prompt spec fails if an edit stops one from matching.
          BUILDER_BULLETS = [
            <<~MD,
              - Do not call `create_domain` or `create_entity` for a system you hand to the build: it designs the
                entities from the flows and reuses an existing entity when the flows match an object to its id.
            MD
            <<~MD,
              - Do not call `create_domain` or `create_entity` for a system you hand to the build: it designs the
                entities from the journeys and reuses an existing entity when the journeys match an object to its
                id.
            MD
            <<~MD
              - A style `list_catalog` lists under `page_skeletons` may be named in `summary` too. Change an
                existing domain's skeleton with `set_domain_skeleton`.
            MD
          ].freeze

          private

          def body
            text = context.admin_only_builds? ? Document.read("subsystem_builds_admin") : document
            return text if context.builder?

            BUILDER_BULLETS.reduce(text) { |stripped, bullet| stripped.sub(bullet, "") }
          end
        end
      end
    end
  end
end
