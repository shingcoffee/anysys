# frozen_string_literal: true

module Banners
  # Marks a message as dismissible. A nil `ttl` hides it for good; a duration
  # hides it until it elapses. `label` is the dismiss button's accessible name.
  Dismissal = Data.define(:label, :ttl) do
    def initialize(label:, ttl: nil)
      super
    end
  end
end
