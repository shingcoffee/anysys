# frozen_string_literal: true

# Hydrates the virtual definition attributes (the body stored on the version
# head) on first read or write instead of at instantiation, so callers that
# never read the body pay no version queries and `includes(current_version:
# :content)` is honoured.
#
# The find-time Current customer / Shared Resources mode is pinned, so a later
# hydrate resolves the same override line the record was loaded under.
# Writers hydrate before assigning, so a later hydrate cannot clobber the
# value. Each model's `reload_definition_from_head!` must call
# `clear_pending_definition_hydration!` so explicit reloads stay eager.
# Named accessors are not wrapped (RSpec `any_instance` can't stub methods
# on a prepended module); generated ones go through `_read_attribute` /
# `_write_attribute`.
module LazyDefinition
  extend ActiveSupport::Concern

  included do
    class_attribute :lazy_definition_attribute_names, instance_writer: false, default: []
  end

  class_methods do
    def lazy_definition_attributes(*names)
      self.lazy_definition_attribute_names = names.map(&:to_s).freeze
      after_find :defer_definition_hydration!
      prepend LazyDefinition::Hydration
    end
  end

  def defer_definition_hydration!
    @lazy_definition_context = {
      customer: Current.customer,
      shared_resources_mode: Current.shared_resources_mode
    }
  end

  def hydrate_definition!
    context = @lazy_definition_context
    return if context.nil?

    @lazy_definition_context = nil
    Current.set(**context) { reload_definition_from_head! }
  end

  def clear_pending_definition_hydration!
    @lazy_definition_context = nil
  end

  def lazy_definition_attribute?(name)
    self.class.lazy_definition_attribute_names.include?(name.to_s)
  end

  module Hydration
    def _read_attribute(attr_name, &block)
      hydrate_definition! if lazy_definition_attribute?(attr_name)
      super
    end

    def _write_attribute(attr_name, value)
      hydrate_definition! if lazy_definition_attribute?(attr_name)
      super
    end

    def read_attribute(attr_name, &block)
      hydrate_definition! if lazy_definition_attribute?(attr_name)
      super
    end

    def write_attribute(attr_name, value)
      hydrate_definition! if lazy_definition_attribute?(attr_name)
      super
    end

    def attributes
      hydrate_definition!
      super
    end

    def attributes_before_type_cast
      hydrate_definition!
      super
    end

    def dup
      hydrate_definition!
      super
    end
  end
end
