# frozen_string_literal: true

module Platform
  module Customers
    # The tenant's administrators (owner and admin roles), oldest first, with
    # their contact address and when each last signed in.
    class TeamComponent < ApplicationComponent
      include Formatting

      def initialize(overview:)
        @overview = overview
      end

      def administrators = @overview.administrators

      def more_count = @overview.more_administrators
    end
  end
end
