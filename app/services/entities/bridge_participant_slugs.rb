# frozen_string_literal: true

module Entities
  # The attribute slugs of a bridge entity's two participant references: the
  # source entity's first, the target's second. Entity names are not unique,
  # so two participants may share a name; the target then takes a `_2` suffix
  # so the two references never collide.
  #
  # @example
  #   Entities::BridgeParticipantSlugs.for("Student", "Course") # => ["student", "course"]
  #   Entities::BridgeParticipantSlugs.for("Person", "Person")  # => ["person", "person_2"]
  module BridgeParticipantSlugs
    module_function

    def for(source_name, target_name)
      source = EntityEntry.attribute_slug_for(source_name)
      target = EntityEntry.attribute_slug_for(target_name)
      [source, target == source ? "#{target}_2" : target]
    end
  end
end
