# frozen_string_literal: true

module Banners
  # A link on the right of a banner. A primary action renders as a button, the
  # rest as quiet links; `turbo_method` sends a non-GET link through Turbo.
  Action = Data.define(:label, :href, :primary, :external, :turbo_method) do
    def initialize(label:, href:, primary: false, external: false, turbo_method: nil)
      super
    end
  end
end
