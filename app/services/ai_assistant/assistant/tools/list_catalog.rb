# frozen_string_literal: true

require "ruby_llm"

module AiAssistant
  module Assistant
    module Tools
      # Native ruby_llm adapter backed by the current assistant tool session.
      class ListCatalog < RubyLLM::Tool
        description "List the entities of the domain this conversation works on (every entity of this tenant when it works on none), their launched form pages (action key, audiences, entity_id and processing_id with their names), the form processing those pages can use each with its id, the active page styles (page_skeletons) and each domain's current page_skeleton key. Names are labels and may repeat; refer to entities and processing by id."

        def initialize(session:)
          @session = session
        end

        def name = "list_catalog"

        def execute
          @session.call("list_catalog", {})
        end
      end
    end
  end
end
