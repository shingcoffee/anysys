# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        # The tenant's live entity definitions in the public vocabulary.
        class EntityCatalog < Section
          heads "This workspace's entities"

          private

          def body
            <<~TEXT
              #{domains_copy}

              #{entities_copy}
            TEXT
          end

          def domains_copy
            <<~TEXT
              Domains (sub-systems) in this workspace. Every entity belongs to one domain.
              Call `create_domain` to start a new business area, then `create_entity` with that `domain` name.
              Adding to an existing sub-system: reuse its name from this list. Never invent a domain name that is not listed unless you create it first.
              #{focus_copy}
              ```json
              #{json(context.domain_catalog)}
              ```
            TEXT
          end

          def focus_copy
            domain = context.working_domain
            return "" unless domain && context.domain_catalog.any? { |row| !row.key?("entities") }

            "This conversation works on the #{plain(domain.name)} domain, so only its entities (and any the admin " \
              "mentioned) are listed; the other domains are listed by name only. If the admin means an entity of " \
              "another domain, ask them to mention it.\n"
          end

          def entities_copy
            catalog = context.entity_catalog
            return empty_copy if catalog.empty?

            <<~TEXT
              Live customer-owned entity definitions in this tenant, in the public vocabulary.
              Each is identified by its `id`; names are labels and may repeat. To change one, call
              `get_entity` with its `entity_id`, then `update_entity`. `create_entity` always creates a
              new entity, even under a name already listed. Reference a listed entity by its `id`
              (`related_entity_id`, `entity_id`). Groups use `key`; attributes reference them with `group`.

              ```json
              #{json(catalog)}
              ```
            TEXT
          end

          def empty_copy
            domain = context.working_domain
            return "This workspace has no entities yet. Anything you define is a create." unless domain

            "The #{plain(domain.name)} domain has no entities yet. Anything you define for it is a create."
          end
        end
      end
    end
  end
end
