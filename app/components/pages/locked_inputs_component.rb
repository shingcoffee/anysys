# frozen_string_literal: true

module Pages
  # Read-only summary of the records a page's locked inputs are filled with,
  # e.g. "Student — Alice Wang" on the step that adds her courses. +bindings+
  # come from Pages::InputBindings, already checked for this tenant and viewer.
  # Public pages omit person-record items so an anonymous visitor cannot see a
  # member's real name (the server may have bound that member from the email
  # they typed, which would also reveal the email is registered).
  class LockedInputsComponent < ApplicationComponent
    Item = Data.define(:label, :value)

    def initialize(page:, bindings:, audience: nil)
      @page = page
      @records = bindings.respond_to?(:records) ? bindings.records : {}
      @bindings = bindings.to_h
      @audience = (audience || EntityAttributeAudience.for_user(Current.user, customer_id: Current.customer_id || page.customer_id)).to_s
    end

    def render? = items.any?

    def items
      @items ||= @page.page_inputs.filter_map do |input|
        id = @bindings[input["field"]]
        attribute = reference_attribute(input["field"])
        next if id.blank? || attribute.nil?
        next if hide_person_from_public?(input)

        Item.new(label: attribute["name"].to_s, value: record_label(input, attribute, id))
      end
    end

    private

    def hide_person_from_public?(input)
      return false unless @audience == EntityAttributeAudience::PUBLIC

      Entity.where(customer_id: [Current.customer_id || @page.customer_id, nil]).find_by(id: input["entity_id"])&.person?
    end

    def reference_attribute(slug)
      Array(@page.entity&.property_schema_json).grep(Hash).find { |attribute| attribute["name_slug"] == slug }
    end

    def record_label(input, attribute, id)
      entry = @records[input["field"]] || EntityEntry.find_by(id: id, customer_id: Current.customer_id, entity_id: input["entity_id"])
      picker = Entities::BridgeParticipants.pickers([attribute], customer_id: Current.customer_id).first
      label_field = picker.dig("config", "label_field").to_s
      Entities::ReferenceLabels.text(entry&.data_json.to_h[label_field], id)
    end
  end
end
