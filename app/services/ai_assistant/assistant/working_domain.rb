# frozen_string_literal: true

module AiAssistant
  module Assistant
    # The domain a chat turn works on, when the conversation shows one: the
    # domain of an entity the admin's latest message mentions, a domain that
    # message names, the domain of the entity or page pinned to the
    # workspace, else the domain the conversation's latest sub-system build
    # works in. Nil when none does, and the turn may touch the whole workspace.
    class WorkingDomain
      def self.call(...) = new(...).call

      # +mentions+: the latest user message's mentions (Mentions::Mention).
      # +pinned_entity+: the entity the workspace is pinned to, or nil.
      def initialize(conversation:, mentions:, pinned_entity:)
        @conversation = conversation
        @mentions = mentions
        @pinned_entity = pinned_entity
      end

      def call
        domain_of(@mentions.find { |mention| mention.kind == "entity" }&.record) || named || domain_of(@pinned_entity) || built
      end

      private

      def customer_id = @conversation.customer_id
      def domains = @domains ||= EntityDomain.for_customer(customer_id).to_a

      def domain_of(entity)
        id = entity && EntityDomains::Memberships.domain_id_for(customer_id, entity.id)
        id && domains.find { |domain| domain.id == id }
      end

      # The longest domain name the message contains, so "Venue Bookings"
      # wins over "Bookings". A name in a script without spaces between
      # words matches anywhere in the text.
      def named
        text = @conversation.messages.where(role: "user").order(:id).last&.body.to_s
        return if text.blank?

        domains.select { |domain| domain.name.present? && text.match?(pattern(domain.name)) }.max_by { |domain| domain.name.length }
      end

      def pattern(name)
        escaped = Regexp.escape(name.to_s.squish)
        name.to_s.ascii_only? ? /(?<![[:alnum:]])#{escaped}(?![[:alnum:]])/i : /#{escaped}/i
      end

      def built
        id = @conversation.subsystem_builds.order(:id).last&.results_json&.dig("domain_id")
        id && domains.find { |domain| domain.id == id }
      end
    end
  end
end
