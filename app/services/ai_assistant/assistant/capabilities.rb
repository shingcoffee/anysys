# frozen_string_literal: true

module AiAssistant
  module Assistant
    # What the chat assistant offers the admin using it. The platform owner
    # gets the whole builder: entities, pages, flowcharts and `@` mentions.
    # Customer admins get sub-system builds, website pages and the help guides.
    #
    # This narrows the chat only. A sub-system build still writes entities and
    # pages for a customer admin in the background, through operations whose
    # `available?` must therefore stay open to them.
    class Capabilities
      CUSTOMER_TOOLS = %w[start_subsystem_build].freeze

      def self.for(user) = new(user)

      def initialize(user)
        @user = user
      end

      def builder?
        @user.respond_to?(:platform_owner?) && @user.platform_owner?
      end

      # @param name [String, Symbol] a chat tool or operation key
      def tool?(name)
        builder? || CUSTOMER_TOOLS.include?(name.to_s)
      end
    end
  end
end
