# frozen_string_literal: true

module EntityDefinitions
  module Api
    # One string for an entity reference however the call wrote it:
    # "id:12" for an existing entity, "ref:course" for one defined in the same
    # call. Nil when the reference is neither.
    module EntityKey
      module_function

      def for(id: nil, ref: nil)
        ref = ref.to_s.strip
        return "ref:#{ref}" if ref.present?
        return nil unless id.is_a?(Integer) || id.to_s.match?(/\A\d+\z/)

        "id:#{id.to_i}"
      end

      def id_of(key)
        key.to_s.delete_prefix("id:").to_i if key.to_s.start_with?("id:")
      end

      def ref_of(key)
        key.to_s.delete_prefix("ref:") if key.to_s.start_with?("ref:")
      end
    end
  end
end
