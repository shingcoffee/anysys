# frozen_string_literal: true

module Platform
  module Customers
    # The account that created the tenant: its sign-up email first, then
    # whether the address is confirmed and how the account has been used.
    class SignupComponent < ApplicationComponent
      include Formatting

      def initialize(founder:)
        @founder = founder
      end

      attr_reader :founder

      def mail_href = "mailto:#{founder.email}"

      def confirmed? = founder.confirmed?

      def sign_in_count = helpers.number_with_delimiter(founder.sign_in_count.to_i)
    end
  end
end
